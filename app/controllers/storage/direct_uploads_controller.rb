class Storage::DirectUploadsController < ActiveStorage::DirectUploadsController
  include Authentication

  def create
    args = blob_args.except(:metadata)
    unless EditorUpload.allowed?(args[:byte_size], args[:content_type]) &&
        args[:filename].is_a?(String) && args[:filename].present? &&
        args[:checksum].is_a?(String) && args[:checksum].match?(/\A[A-Za-z0-9+\/]{22}==\z/)
      return head :unprocessable_content
    end

    render json: direct_upload_json(ActiveStorage::Blob.create_before_direct_upload!(**args))
  end

  private
    def request_authentication
      head :unauthorized
    end
end
