# _data/yonlendirmeler.yml'deki her eski adres için yönlendirme sayfası üretir.
# GitHub Pages sunucu tarafı yönlendirme desteklemediği için standart yöntem:
# meta refresh + canonical + görünür bağlantı. Site haritasına girmez, arama motorlarına
# "dizine ekleme, yeni adrese git" der.
module Baydrogo
  class Yonlendirmeler < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      Array(site.data["yonlendirmeler"]).each do |y|
        eski, yeni = y["eski"].to_s, y["yeni"].to_s
        next if eski.empty? || yeni.empty?
        sayfa = Jekyll::PageWithoutAFile.new(site, site.source, eski, "index.html")
        hedef = site.config["url"].to_s + site.config["baseurl"].to_s + yeni
        sayfa.content = <<~HTML
          <!DOCTYPE html>
          <html lang="en">
          <head>
            <meta charset="utf-8">
            <title>Moved to #{yeni}</title>
            <link rel="canonical" href="#{hedef}">
            <meta name="robots" content="noindex">
            <meta http-equiv="refresh" content="0; url=#{yeni}">
          </head>
          <body>
            <p>This page has moved to <a href="#{yeni}">#{hedef}</a>.</p>
          </body>
          </html>
        HTML
        sayfa.data["layout"] = nil
        sayfa.data["sitemap"] = false
        site.pages << sayfa
      end
    end
  end
end
