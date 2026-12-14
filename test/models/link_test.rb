require "test_helper"

class LinkTest < ActiveSupport::TestCase
  test "only absolute HTTP and HTTPS URLs can become links" do
    %w[https://example.org/path http://example.org].each do |url|
      link = Link.new(title: "Example", url: url)
      assert link.valid?
      assert_equal url, link.http_url
    end

    [ nil, "https:///missing-host", "invalid url", "javascript:void(0)//https://example.org" ].each do |url|
      link = Link.new(title: "Example", url: url)
      assert_nil link.http_url
      assert link.invalid?
    end
  end
end
