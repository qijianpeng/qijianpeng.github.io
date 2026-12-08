# frozen_string_literal: true

module EnglishPages
  LANGUAGE = "en-US"

  # Keep one collection of posts, projects, and announcements. Render their
  # English counterparts as pages after Jekyll has built the archives and pagers.
  def self.generate(site)
    existing = site.pages.to_h { |page| [page.url, page] }
    originals = site.pages.select do |page|
      !page.data["dropdown"] && (page.data["en"] || page.url.start_with?("/blog/"))
    end
    originals += site.posts.docs.reject { |post| post.data["external_source"] }
    %w[news projects].each do |collection|
      originals += site.collections.fetch(collection).docs.select { |doc| doc.data["en"] }
    end

    routes = site.data["english_routes"] = {}
    originals.each do |source|
      path = source.url.delete_suffix("index.html")
      english_path = "/en#{path}"
      routes[path] = english_path
      source.data["alternate_url"] = english_path
      english = existing[english_path] || translated_page(site, source, english_path)
      english.data["lang"] = LANGUAGE
      english.data["alternate_url"] = path
      site.pages << english unless existing.key?(english_path)
    end
  end

  def self.translated_page(site, source, path)
    translation = source.data.fetch("en", {})
    # The pagination plugin supplies some index pages without a source extension.
    extension = source.extname.to_s
    extension = ".html" if extension.empty?
    page = Jekyll::PageWithoutAFile.new(site, site.source, path, "index#{extension}")
    page.data.merge!(source.data).merge!(translation.except("content"))
    page.data.merge!("permalink" => path, "nav" => false, "path" => source.relative_path)
    page.content = translation.fetch("content", source.content)
    page.pager = source.pager if source.respond_to?(:pager)
    if source.is_a?(Jekyll::Archives::Archive)
      page.data.merge!("title" => source.title, "date" => source.date, "posts" => source.posts)
    end
    page
  end

  module Filters
    def localized_url(url)
      return url unless @context.registers[:page]["lang"] == LANGUAGE && url.to_s.start_with?("/")

      path, separator, remainder = url.partition(/[?#]/)
      path = path.delete_suffix("index.html")
      routes = @context.registers[:site].data.fetch("english_routes")
      translated = routes[path] || routes["#{path}/"]
      translated ? translated + separator + remainder : url
    end

    def localized_field(record, key)
      if @context.registers[:page]["lang"] == LANGUAGE && record["en"]&.key?(key)
        return record["en"][key]
      end
      record[key]
    end

    def translate_values(value, dictionary)
      case value
      when Hash then value.transform_values { |child| translate_values(child, dictionary) }
      when Array then value.map { |child| translate_values(child, dictionary) }
      else dictionary.fetch(value, value)
      end
    end
  end
end

Jekyll::Hooks.register(:site, :pre_render) { |site, _payload| EnglishPages.generate(site) }
Liquid::Template.register_filter(EnglishPages::Filters)
