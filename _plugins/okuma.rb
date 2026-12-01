# Okuma: micro.blog kitaplıklarını (Bookshelves) site derlenirken çeker.
# Her raf `_config.yml` → `okuma:` altında bir micro.blog sayfasına bağlıdır;
# kitap listesi o sayfanın `index.json`'undan, kapaklar sayfanın HTML'inden alınır.
# Kapaklar indirilip siteden sunulur: okurun tarayıcısı micro.blog'a bağlanmaz.
# Sonuç: site.data["okuma"] = [{ "baslik", "kitaplar" => [{ "ad", "yazar", "isbn", "kapak", "renk" }] }]
require "json"
require "net/http"
require "uri"
require "cgi"
require "fileutils"

module Baydrogo
  class Okuma < Jekyll::Generator
    priority :high
    KLASOR = "assets/okuma"

    def generate(site)
      raflar = site.config["okuma"]
      return unless raflar.is_a?(Array)
      return if ENV["OKUMA_KAPALI"]
      onbellek = File.join(site.source, ".jekyll-cache", "okuma")
      FileUtils.mkdir_p(File.join(onbellek, KLASOR))
      site.data["okuma"] = raflar.map { |r| raf(site, onbellek, r) }.compact
    end

    private

    def raf(site, onbellek, r)
      kok = r["adres"].to_s.sub(%r{/*\z}, "/")
      json = getir(kok + "index.json")
      return nil unless json
      kapaklar = kapak_adresleri((getir(kok) || "").dup.force_encoding("UTF-8"))
      kitaplar = Array(JSON.parse(json)["items"]).map do |k|
        ad = k["content_text"].to_s.strip
        isbn = k.dig("_microblog", "isbn").to_s.gsub(/[^0-9Xx]/, "")
        {
          "ad" => ad,
          "yazar" => Array(k["authors"]).map { |a| a["name"] }.compact.join(", "),
          "isbn" => isbn,
          "renk" => k.dig("_microblog", "background_color").to_s[/\A#\h{3,6}\z/],
          "kapak" => kapak(site, onbellek, kapaklar[ad], isbn.empty? ? k["id"].to_s : isbn)
        }
      end
      { "baslik" => r["baslik"].to_s, "kitaplar" => kitaplar }
    rescue JSON::ParserError => e
      Jekyll.logger.warn "Okuma:", "#{kok} okunamadı (#{e.class})"
      nil
    end

    # "Cover for <ad>" alt metnine sahip görsellerin asıl (küçültülmemiş) adresleri
    def kapak_adresleri(html)
      sonuc = {}
      html.scan(/<img\b[^>]*>/i) do |img|
        alt = img[/alt="Cover for ([^"]*)"/, 1]
        src = img[/src="([^"]*)"/, 1]
        next unless alt && src
        src = CGI.unescapeHTML(src)
        # micro.blog'un 300 px'e küçültülmüş kopyası (asıllar birkaç MB olabiliyor)
        src = src.sub(%r{/photos/\d+px/}, "/photos/300px/")
        sonuc[CGI.unescapeHTML(alt).strip] = src if src =~ %r{\Ahttps://}
      end
      sonuc
    end

    def kapak(site, onbellek, adres, kimlik)
      return nil unless adres
      uzanti = File.extname(CGI.unescape(URI(adres).path)).downcase
      uzanti = ".jpg" unless %w[.jpg .jpeg .png .webp].include?(uzanti)
      ad = "#{kimlik.gsub(/[^0-9A-Za-z_-]/, '')}#{uzanti}"
      yol = File.join(onbellek, KLASOR, ad)
      unless File.exist?(yol)
        veri = getir(adres)
        return nil unless veri
        File.binwrite(yol, veri)
      end
      site.static_files << Jekyll::StaticFile.new(site, onbellek, KLASOR, ad)
      "/#{KLASOR}/#{ad}"
    rescue URI::Error
      nil
    end

    def getir(adres, kalan = 3)
      uri = URI(adres)
      yanit = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) { |h| h.get(uri.request_uri) }
      if yanit.is_a?(Net::HTTPRedirection) && kalan > 0
        return getir(URI.join(adres, yanit["location"]).to_s, kalan - 1)
      end
      return nil unless yanit.is_a?(Net::HTTPSuccess)
      yanit.body
    rescue StandardError => e
      Jekyll.logger.warn "Okuma:", "#{adres} alınamadı (#{e.class})"
      nil
    end
  end
end
