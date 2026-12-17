class Storage::RepresentationsController < ActiveStorage::Representations::RedirectController
  include StorageDownload
  include ActiveStorage::Streaming

  def proxy
    no_store
    send_blob_stream @representation, disposition: params[:disposition]
  end
end
