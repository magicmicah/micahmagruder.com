class LegacyAttachmentInventory
  PATH = %r{/rails/active_storage/(?:blobs|representations|disk)/}i

  def self.each
    return enum_for(__method__) unless block_given?

    ActiveRecord::Base.while_preventing_writes do
      ActionText::RichText.find_each do |text|
        html = text.body_before_type_cast.to_s
        next unless PATH.match?(html)

        fragment = Nokogiri::HTML5.fragment(html)
        fragment.css("action-text-attachment[sgid]").each do |node|
          # A normal Trix embed carries its own generated URL.
          node.remove if ActionText::Attachable.from_node(node).is_a?(ActiveStorage::Blob)
        end
        yield "#{text.record_type}##{text.record_id}.#{text.name}" if PATH.match?(fragment.to_html)
      end

      { Post => %i[body_html], Page => %i[content_html], Link => %i[url comment] }.each do |model, columns|
        model.select(:id, *columns).find_each do |record|
          columns.each do |column|
            yield "#{model.name}##{record.id}.#{column}" if PATH.match?(record[column].to_s)
          end
        end
      end
    end
  end
end
