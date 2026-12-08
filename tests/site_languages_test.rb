# Run after a Jekyll build: SITE_DIR=_site bundle exec ruby tests/site_languages_test.rb
require "minitest/autorun"
require "nokogiri"
require "pathname"

class SiteLanguagesTest < Minitest::Test
  SITE = Pathname.new(ENV.fetch("SITE_DIR", File.expand_path("../_site", __dir__)))
  NAV = {
    "About" => "/",
    "Publications" => "/publications/",
    "Projects" => "/projects/",
    "Repositories" => "/repositories/",
    "CV" => "/cv/",
    "Blog" => "/blog/",
  }.freeze

  def document(url)
    file = SITE.join(url.delete_prefix("/"), "index.html")
    assert file.file?, "Missing page #{url}"
    Nokogiri::HTML(file.read)
  end

  def test_navigation_stays_in_the_selected_language
    NAV.each_value do |path|
      english = document("/en#{path}")
      links = english.css("#navbar .navbar-nav a")
      NAV.each do |label, target|
        assert links.any? { |a| a["href"] == "/en#{target}" && a.text.strip.start_with?(label) },
               "Missing English #{label} link on /en#{path}"
      end
      chinese = document(path)
      assert_equal "zh-CN", chinese.at_css("html")["lang"]
      assert_empty chinese.css('#navbar .navbar-nav a[href^="/en/"]')
    end
  end

  def test_language_switch_round_trips_on_every_translated_page
    files = SITE.glob("en/**/index.html")
    refute_empty files
    files.each do |file|
      path = "/" + file.relative_path_from(SITE).to_s.delete_suffix("index.html")
      chinese_path = path.delete_prefix("/en")
      english = document(path)
      assert_equal "en-US", english.at_css("html")["lang"], path
      assert_equal chinese_path, english.at_css("#navbar .language-switch")&.attr("href"), path
      assert_equal path, document(chinese_path).at_css("#navbar .language-switch")&.attr("href"), chinese_path
    end
  end

  def test_english_lists_preserve_records_and_present_english_text
    {
      "/" => ".news tbody tr, .news table > tr",
      "/news/" => ".news tbody tr, .news table > tr",
      "/publications/" => "ol.bibliography > li",
      "/projects/" => ".projects .card",
      "/cv/" => ".cv .card",
      "/blog/" => ".post-list > li",
    }.each do |path, selector|
      original_count = document(path).css(selector).size
      assert_operator original_count, :>, 0, path
      main = document("/en#{path}").at_css('[role="main"]')
      assert_equal original_count, main.css(selector).size, path
      # BibTeX downloads retain the original publication metadata.
      main.css("script, style, .bibtex").remove
      refute_match(/\p{Han}/, main.text, path)
    end
    older = document("/en/blog/").at_xpath("//a[normalize-space(.)='Older']")
    assert_equal "/en/blog/page/2/", older["href"]
    refute_empty document(older["href"]).css(".post-list > li")
  end
end
