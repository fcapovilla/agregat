defmodule AgregatWeb.FolderController do
  use AgregatWeb, :controller

  alias Agregat.Feeds
  alias Agregat.Feeds.Folder

  # Only these folder fields may be set through the web forms. Everything else
  # (especially user_id) is rejected to prevent mass assignment.
  @allowed_params ~w(title position)

  def new(conn, _params) do
    changeset = Feeds.change_folder(%Folder{})
    render(conn, "new.html", changeset: changeset)
  end

  def create(conn, %{"folder" => folder_params}) do
    folder_params =
      folder_params
      |> Map.take(@allowed_params)
      |> Map.put("user_id", conn.assigns.current_user.id)

    case Feeds.create_folder(folder_params) do
      {:ok, _} ->
        conn
        |> put_flash(:info, gettext("Folder created successfully."))
        |> redirect(to: Routes.live_path(conn, AgregatWeb.AppLive))

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, "new.html", changeset: changeset)
    end
  end

  def edit(conn, %{"id" => id}) do
    folder = Feeds.get_folder!(id, user_id: conn.assigns.current_user.id)
    changeset = Feeds.change_folder(folder)
    render(conn, "edit.html", folder: folder, changeset: changeset)
  end

  def update(conn, %{"id" => id, "folder" => folder_params}) do
    folder = Feeds.get_folder!(id, user_id: conn.assigns.current_user.id)
    folder_params = Map.take(folder_params, @allowed_params)

    case Feeds.update_folder(folder, folder_params) do
      {:ok, _} ->
        conn
        |> put_flash(:info, gettext("Folder updated successfully."))
        |> redirect(to: Routes.live_path(conn, AgregatWeb.AppLive))

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, "edit.html", folder: folder, changeset: changeset)
    end
  end
end
