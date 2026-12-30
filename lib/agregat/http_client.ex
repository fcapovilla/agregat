defmodule Agregat.HttpClient do
  use Tesla

  import Bitwise

  adapter(Tesla.Adapter.Hackney)

  plug Tesla.Middleware.Headers, [{"user-agent", "Agregat"}]
  plug Tesla.Middleware.Timeout, timeout: 10_000

  @max_redirects 5

  @doc """
  Performs a GET request after validating the URL, protecting against
  SSRF: only http/https URLs whose host resolves exclusively to public
  IP addresses are requested. Redirects are followed manually (instead of
  with `Tesla.Middleware.FollowRedirects`) so that every hop is validated,
  preventing a public URL from redirecting to an internal one.
  """
  def safe_get(url, redirects_left \\ @max_redirects)

  def safe_get(url, redirects_left) do
    with :ok <- validate_url(url) do
      case get(url) do
        {:ok, %Tesla.Env{status: status} = env} when status in 300..399 ->
          location = Tesla.get_header(env, "location")

          if redirects_left > 0 and is_binary(location) do
            safe_get(URI.merge(url, location) |> URI.to_string(), redirects_left - 1)
          else
            {:ok, env}
          end

        other ->
          other
      end
    end
  end

  # Accepts only http/https URLs whose host is public.
  defp validate_url(url) do
    uri = URI.parse(url)

    with scheme when scheme in ["http", "https"] <- uri.scheme,
         host when is_binary(host) <- uri.host,
         :ok <- public_host?(host) do
      :ok
    else
      {:error, _} = error -> error
      _ -> {:error, "Invalid URL: " <> url}
    end
  end

  # An IP literal is checked directly; a hostname is resolved and every
  # resulting address must be public.
  defp public_host?(host) do
    case :inet.parse_address(String.to_charlist(host)) do
      {:ok, ip} ->
        if public_ip?(ip),
          do: :ok,
          else: {:error, "Blocked internal address: " <> host}

      {:error, _} ->
        ips = resolve_host(host)

        cond do
          ips == [] ->
            {:error, "Could not resolve host: " <> host}

          Enum.all?(ips, &public_ip?/1) ->
            :ok

          true ->
            {:error, "Blocked internal address: " <> host}
        end
    end
  end

  defp resolve_host(host) do
    charlist = String.to_charlist(host)

    ipv4 =
      case :inet.getaddrs(charlist, :inet) do
        {:ok, ips} -> ips
        _ -> []
      end

    ipv6 =
      case :inet.getaddrs(charlist, :inet6) do
        {:ok, ips} -> ips
        _ -> []
      end

    ipv4 ++ ipv6
  end

  # Blocks 0/8, 10/8, 100.64/10 (CGNAT), 127/8, 169.254/16 (link-local),
  # 172.16/12, 192.168/16 and 224/4 and above (multicast/reserved).
  # Skipped when ALLOW_LOCAL_ADDRESSES env var is set to a truthy value.
  defp public_ip?({a, b, _c, _d}) do
    if allow_local_addresses?(), do: true, else: not (
      a == 0 or
        a == 10 or
        a == 127 or
        a >= 224 or
        (a == 100 and b in 64..127) or
        (a == 169 and b == 254) or
        (a == 172 and b in 16..31) or
        (a == 192 and b == 168)
    )
  end

  defp public_ip?({0, 0, 0, 0, 0, 0, 0, 0}), do: allow_local_addresses?()
  defp public_ip?({0, 0, 0, 0, 0, 0, 0, 1}), do: allow_local_addresses?()

  # IPv4-mapped IPv6 addresses (::ffff:a.b.c.d) are checked as IPv4.
  defp public_ip?({0, 0, 0, 0, 0, 0xFFFF, w6, w7}) do
    public_ip?({w6 >>> 8, w6 &&& 0xFF, w7 >>> 8, w7 &&& 0xFF})
  end

  # Blocks link-local (fe80::/10) and unique local (fc00::/7) addresses.
  # Skipped when ALLOW_LOCAL_ADDRESSES env var is set to a truthy value.
  defp public_ip?({a, _b, _c, _d, _e, _f, _g, _h}) do
    if allow_local_addresses?(),
      do: true,
      else: not ((a &&& 0xFFC0) == 0xFE80 or (a &&& 0xFE00) == 0xFC00)
  end

  # Reads ALLOW_LOCAL_ADDRESSES env var. Truthy values: "1", "true", "yes".
  defp allow_local_addresses? do
    case System.get_env("ALLOW_LOCAL_ADDRESSES") do
      val when val in ["1", "true", "yes"] -> true
      _ -> false
    end
  end
end
