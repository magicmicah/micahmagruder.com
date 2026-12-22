require "test_helper"

class LinkTest < ActiveSupport::TestCase
  test "accepts ordinary absolute HTTP and HTTPS URLs without changing them" do
    [
      "http://example.org",
      "https://www.example.org/path?q=hello%20world&lang=en#section",
      "HTTPS://Example.ORG:8443/a-b",
      "https://xn--bcher-kva.example/",
      "https://example.org./",
      "http://localhost:3000/",
      "http://192.0.2.1/",
      "https://[2001:db8::1]/"
    ].each do |url|
      link = Link.new(title: "Example", url: url)
      assert link.valid?, url.inspect
      assert_equal url, link.http_url
      assert_equal url, link.url
    end
  end

  test "rejects missing relative and unsupported URLs" do
    [ nil, "", "/path", "//example.org/path", "example.org", "http:example.org",
      "ftp://example.org/file", "mailto:reader@example.org", "about:blank" ].each do |url|
      assert_invalid_url(url)
    end
  end

  test "validates the entire stored value" do
    [ "prefix https://example.org", "https://example.org suffix",
      " https://example.org", "https://example.org ", "https:///path",
      "https://", "https://example.org:invalid/", "https://example.org:65536/",
      "https://example.org/%", "https://example.org/%GG",
      "https://example.org/?q=%GG", "https://example.org/#%GG" ].each do |url|
      assert_invalid_url(url)
    end
  end

  test "requires a valid hostname or IP literal" do
    [ "https://bad_host.example/", "https://-example.org/", "https://example-.org/",
      "https://example..org/", "https://.example.org/", "https://./",
      "https://#{'a' * 64}.example/", "https://#{([ 'a' * 63 ] * 4).join('.')}/",
      "https://999.999.999.999/", "https://example.123/", "https://[invalid]/" ].each do |url|
      assert_invalid_url(url)
    end
  end

  test "rejects every raw ASCII control character anywhere in a URL" do
    [ *(0..31), 127 ].each do |codepoint|
      control = codepoint.chr
      [ "#{control}https://example.org/", "https://example.org/#{control}path",
        "https://example.org/?q=#{control}", "https://example.org/#part#{control}" ].each do |url|
        assert_invalid_url(url)
      end
    end
  end

  test "invalid updates preserve the previously stored URL" do
    link = Link.create!(title: "Example", url: "https://example.org/original")

    assert_not link.update(url: "https://bad_host.example/")
    assert_equal "https://example.org/original", link.reload.url
  end

  test "legacy invalid URLs are not returned for rendering" do
    link = Link.create!(title: "Example", url: "https://example.org/")
    link.update_column(:url, "https://bad_host.example/")

    assert_nil link.reload.http_url
    assert_not link.update(title: "Changed")
  end

  private

  def assert_invalid_url(url)
    link = Link.new(title: "Example", url: url)
    assert_nil link.http_url, url.inspect
    assert link.invalid?, url.inspect
    assert_includes link.errors[:url], "must be a valid HTTP or HTTPS URL", url.inspect
  end
end
