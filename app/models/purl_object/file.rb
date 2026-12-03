# frozen_string_literal: true

class PurlObject
  # File object within a PURL document
  class File
    attr_reader :druid, :resource_id

    def self.client
      Thread.current[:client] ||= HTTP.persistent(Settings.stacks.host)
    end

    # @param [String] druid
    # @param [Hash] file_json a file from the public Cocina JSON
    # @param [String] resource_id the IIIF canvas identifier for the file's file set
    def initialize(druid, file_json, resource_id:)
      @druid = druid
      @file_json = file_json
      @resource_id = resource_id
    end

    def filename
      file_json['filename']
    end

    def mimetype
      file_json['hasMimeType']
    end

    def file_url
      format(Settings.stacks.file_url, druid: druid, filename: CGI.escape(filename))
    end

    def content
      return @content if defined?(@content)

      @content = fetch(file_url)
    end

    def to_solr
      return if content.nil?

      indexer = FullTextIndexer.new(self)

      return if mimetype == 'application/xml' && !indexer.alto?

      indexer.to_solr
    end

    private

    attr_reader :file_json

    def fetch(url)
      response = PurlObject::File.client.get(url)
      response.body.to_s if response.status.success?
    end
  end
end
