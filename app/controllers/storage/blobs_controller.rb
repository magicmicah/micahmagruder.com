class Storage::BlobsController < ActiveStorage::Blobs::RedirectController
  include StorageDownload
  include ActiveStorage::Streaming

  def proxy
    no_store
    if request.headers["Range"].present?
      send_blob_byte_range_data @blob, request.headers["Range"]
    else
      response.headers["Accept-Ranges"] = "bytes"
      response.headers["Content-Length"] = @blob.byte_size.to_s
      send_blob_stream @blob, disposition: params[:disposition]
    end
  end
end
