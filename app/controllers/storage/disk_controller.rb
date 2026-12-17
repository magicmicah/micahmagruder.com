class Storage::DiskController < ActiveStorage::DiskController
  include Authentication
  allow_unauthenticated_access only: :show

  def show
    key = decode_verified_key&.fetch(:key)
    return head :not_found unless key

    # Untracked variants use variants/<original key>/<digest>.
    blob = ActiveStorage::Blob.find_by!(key: key.start_with?("variants/") ? key.split("/")[1] : key)
    return head :not_found unless authenticated? || AttachmentVisibility.public?(blob)

    no_store
    super
  end

  def update
    token = decode_verified_token
    return head :not_found unless token
    return head :unprocessable_content unless EditorUpload.allowed?(token[:content_length], token[:content_type]) && acceptable_content?(token)

    blob = ActiveStorage::Blob.find_by!(key: token[:key])
    EditorUpload.publish!(blob, request.body)
    head :no_content
  rescue ActiveStorage::IntegrityError
    head :unprocessable_content
  end

  private
    def request_authentication
      head :unauthorized
    end
end
