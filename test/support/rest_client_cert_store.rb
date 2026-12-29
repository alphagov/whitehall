# RestClient builds a new OpenSSL cert store for every request, which parses
# the whole system CA bundle (~3ms). Models publish to Publishing API on
# commit, so across the suite that's tens of thousands of stubbed requests
# paying for a TLS setup that WebMock never uses. Build it once instead.
module MemoisedDefaultSslCertStore
  def default_ssl_cert_store
    @default_ssl_cert_store ||= super
  end
end

RestClient::Request.singleton_class.prepend(MemoisedDefaultSslCertStore)
