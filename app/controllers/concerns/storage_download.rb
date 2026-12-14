module StorageDownload
  extend ActiveSupport::Concern
  include Authentication

  included do
    allow_unauthenticated_access
  end

  private
    # Runs before Rails processes a representation.
    def set_blob
      super
      head :not_found unless performed? || authenticated? || AttachmentVisibility.public?(@blob)
    end
end
