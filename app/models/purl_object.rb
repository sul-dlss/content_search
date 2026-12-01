# frozen_string_literal: true

require 'http'
require 'full_text_indexer'
require 'purl_object/file'
require 'parallel'

# Wrapper for the public Cocina JSON of objects in PURL
class PurlObject
  OCR_MIME_TYPES = %w[application/xml application/alto+xml text/plain].freeze

  def self.client
    HTTP
  end

  attr_reader :druid

  def initialize(druid)
    @druid = druid
  end

  def file_sets
    public_json.dig('structural', 'contains') || []
  end

  def ocr_files
    return to_enum(:ocr_files) unless block_given?

    file_sets.each do |file_set|
      resource_id = resource_id_for(file_set)

      Array(file_set.dig('structural', 'contains')).each do |file|
        yield PurlObject::File.new(druid, file, resource_id: resource_id) if ocr_file?(file)
      end
    end
  end

  def to_solr(options = { in_threads: 8 })
    return to_enum(:to_solr, options) unless block_given?

    # Inject "bookkeeping" document into index first to record last published date
    yield({ id: druid, druid: druid, published: published, resource_id: 'druid' })

    results = Parallel.map(ocr_files, options, &:to_solr)

    # preserving the stream-like API for now..
    results.each { |r| yield r unless r.nil? }
  end

  # The public Cocina is only regenerated when the object is published, so its
  # modification time changes whenever the published content does.
  def published
    public_json['modified']
  end

  private

  def ocr_file?(file)
    file['use'] == 'transcription' &&
      OCR_MIME_TYPES.include?(file['hasMimeType']) &&
      file['size'].to_i <= Settings.maximum_ocr_filesize_to_consider
  end

  # Matches the canvas identifiers PURL uses in its IIIF manifests
  # (see StructuralMetadata::FileSet#cocina_id in sul-dlss/purl).
  # externalIdentifier is usually https://cocina.sul.stanford.edu/fileSet/{druid}-{id},
  # but some file sets have bare identifiers like hx163dc5225_31.
  def resource_id_for(file_set)
    file_set_id = file_set['externalIdentifier'].split('/').last
    return "cocina-fileSet-#{file_set_id}" if file_set_id.start_with?("#{druid}-")

    "cocina-fileSet-#{druid}-#{file_set_id}"
  end

  # An object that isn't published (or isn't public) has no content to index
  def public_json
    @public_json ||= begin
      response = self.class.client.get(format(Settings.purl.public_json_url, druid: druid))
      response.status.success? ? JSON.parse(response.body.to_s) : {}
    end
  end
end
