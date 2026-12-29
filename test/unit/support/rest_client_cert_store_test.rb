require "test_helper"

class RestClientCertStoreTest < ActiveSupport::TestCase
  test "builds the default SSL cert store once rather than for every request" do
    assert_same RestClient::Request.default_ssl_cert_store, RestClient::Request.default_ssl_cert_store
  end
end
