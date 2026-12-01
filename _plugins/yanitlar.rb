# Yanıtlar: İngilizce yazılara micro.blog'da (ve oradan Mastodon/Fediverse'te) gelen yanıtları
# site derlenirken micro.blog'dan çeker; yazının `yanitlar` ve `yanit_adresi` alanlarına yazar.
# Okurun tarayıcısı micro.blog'a bağlanmaz: yanıtlar sayfaya düz HTML olarak gömülür,
# betik/gömülü içerik/dış görseller ayıklanır, avatar gösterilmez.
require "json"
require "net/http"
require "uri"
require "cgi"

module Baydrogo
  class Yanitlar < Jekyll::Generator
    priority :lowest
    ADRES = "https://micro.blog/conversation.js?format=jsonfeed&url="

    def generate(site)
      return if ENV["YANITLAR_KAPALI"]
      kok = site_adresi(site)
      site.posts.docs.each do |g|
        next unless g.data["lang"] == "en"
        veri = getir(ADRES + CGI.escape(kok + g.url))
        next unless veri
        g.data["yanit_adresi"] = veri["home_page_url"]
        g.data["yanitlar"] = Array(veri["items"]).map { |y| yanit(y) }.compact
      end
    end

    private

    # Yerel `jekyll serve` site.url'yi localhost yapar; asıl alan adı CNAME'den okunur
    def site_adresi(site)
      cname = File.join(site.source, "CNAME")
      alan = File.exist?(cname) ? File.read(cname).strip : site.config["url"].to_s.sub(%r{\Ahttps?://}, "")
      "https://#{alan}"
    end

    def getir(adres)
      uri = URI(adres)
      yanit = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 8) { |h| h.get(uri.request_uri) }
      return nil unless yanit.is_a?(Net::HTTPSuccess)
      JSON.parse(yanit.body)
    rescue StandardError => e
      Jekyll.logger.warn "Yanıtlar:", "#{adres} alınamadı (#{e.class})"
      nil
    end

    def yanit(y)
      yazar = y["author"] || {}
      {
        "ad" => (yazar["name"] || yazar.dig("_microblog", "username")).to_s,
        "profil" => guvenli_adres(yazar["url"]),
        "adres" => guvenli_adres(y["url"]),
        "tarih" => y["date_published"],
        "metin" => temizle(y["content_html"].to_s)
      }
    end

    def guvenli_adres(a)
      a.to_s =~ %r{\Ahttps?://} ? a.to_s : nil
    end

    # Dışarıdan gelen HTML'den yalnızca güvenli, metinsel kısımlar kalır
    def temizle(html)
      h = html.dup
      h.gsub!(%r{<(script|style|iframe|object|embed|video|audio|form)\b.*?</\1>}mi, "")
      h.gsub!(%r{<(script|style|iframe|object|embed|video|audio|source|link|meta|input|form)\b[^>]*/?>}mi, "")
      h.gsub!(%r{<img\b[^>]*>}mi, "")                     # dış görsel yok
      h.gsub!(/\s+on\w+\s*=\s*("[^"]*"|'[^']*'|[^\s>]+)/i, "")
      h.gsub!(/\s+(style|class|id|rel|target)\s*=\s*("[^"]*"|'[^']*')/i, "")
      h.gsub!(/href\s*=\s*(["'])\s*javascript:[^"']*\1/i, 'href="#"')
      h.gsub!(%r{<a\b}i, '<a rel="nofollow ugc noopener" target="_blank"')
      h.strip
    end
  end
end
