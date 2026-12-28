defmodule AgregatWeb.FeedController do
  use AgregatWeb, :controller

  alias Agregat.Feeds
  alias Agregat.Feeds.Feed

  # Only these feed fields may be set through the web forms. Everything else
  # (user_id, folder_id, favicon_id, sync metadata...) is rejected to prevent
  # mass assignment.
  @allowed_params ~w(url folder_title update_frequency auto_frequency is_html parsing_settings)

  def index(conn, _params) do
    feeds = Feeds.list_feeds(user_id: conn.assigns.current_user.id)
    render(conn, "index.html", feeds: feeds)
  end

  def new(conn, _params) do
    changeset = Feeds.change_feed(%Feed{})
    folders = Feeds.list_folders(user_id: conn.assigns.current_user.id)
    render(conn, "new.html", changeset: changeset, folders: folders)
  end

  def create(conn, %{"feed" => feed_params}) do
    feed_params =
      feed_params
      |> Map.take(@allowed_params)
      |> Map.put("user_id", conn.assigns.current_user.id)

    feed_params =
      if feed_params["folder_title"] == "" do
        Map.put(feed_params, "folder_title", "Default")
      else
        feed_params
      end

    case Feeds.create_feed(feed_params) do
      {:ok, feed} ->
        Agregat.Syncer.sync_feed(feed)

        conn
        |> put_flash(:info, gettext("Feed created successfully."))
        |> redirect(to: Routes.live_path(conn, AgregatWeb.AppLive))

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, "new.html", changeset: changeset)
    end
  end

  def edit(conn, %{"id" => id}) do
    feed = Feeds.get_feed!(id, user_id: conn.assigns.current_user.id)
    changeset = Feeds.change_feed(feed)
    folders = Feeds.list_folders(user_id: conn.assigns.current_user.id)
    render(conn, "edit.html", feed: feed, changeset: changeset, folders: folders)
  end

  def update(conn, %{"id" => id, "feed" => feed_params}) do
    feed = Feeds.get_feed!(id, user_id: conn.assigns.current_user.id)
    feed_params = Map.take(feed_params, @allowed_params)

    case Feeds.update_feed(feed, feed_params) do
      {:ok, feed} ->
        Agregat.Syncer.sync_feed(feed)

        conn
        |> put_flash(:info, gettext("Feed updated successfully."))
        |> redirect(to: Routes.live_path(conn, AgregatWeb.AppLive))

      {:error, %Ecto.Changeset{} = changeset} ->
        folders = Feeds.list_folders(user_id: conn.assigns.current_user.id)
        render(conn, "edit.html", feed: feed, changeset: changeset, folders: folders)
    end
  end

  def delete(conn, %{"id" => id}) do
    feed = Feeds.get_feed!(id, user_id: conn.assigns.current_user.id)
    {:ok, _feed} = Feeds.delete_feed(feed)

    conn
    |> put_flash(:info, gettext("Feed deleted successfully."))
    |> redirect(to: Routes.feed_path(conn, :index))
  end
end
