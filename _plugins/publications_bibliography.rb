# frozen_string_literal: true

require "jekyll-scholar"

module Jekyll
  class PublicationsBibliographyTag < Scholar::BibliographyTag
    # A journal can assign an issue in a different year from its online citation.
    def group_value(key, entry)
      return super unless key == "year"

      issue_year = entry[:issue_date].to_s[/\b\d{4}\b/]
      issue_year ? issue_year.to_i : super
    end
  end
end

Liquid::Template.register_tag("publications_bibliography", Jekyll::PublicationsBibliographyTag)
