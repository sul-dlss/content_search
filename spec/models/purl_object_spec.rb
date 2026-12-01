# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PurlObject do
  subject(:object) { described_class.new('x') }

  let(:public_json) do
    {
      externalIdentifier: 'druid:x',
      modified: '2021-05-26T23:52:08.000+00:00',
      structural: {
        contains: [
          {
            externalIdentifier: 'https://cocina.sul.stanford.edu/fileSet/x-y',
            structural: {
              contains: [
                { filename: 'y.txt', hasMimeType: 'text/plain', use: 'transcription', size: 10 },
                { filename: 'y.jp2', hasMimeType: 'image/jp2', size: 10 }
              ]
            }
          },
          {
            externalIdentifier: 'https://cocina.sul.stanford.edu/fileSet/x-oversize',
            structural: {
              contains: [
                { filename: 'oversize.txt', hasMimeType: 'text/plain', use: 'transcription', size: 100.gigabytes }
              ]
            }
          },
          {
            externalIdentifier: 'https://cocina.sul.stanford.edu/fileSet/x-z',
            structural: {
              contains: [
                { filename: 'z.pdf', hasMimeType: 'application/pdf', use: 'transcription', size: 10 }
              ]
            }
          }
        ]
      }
    }.to_json
  end
  let(:public_json_response) { instance_double(HTTP::Response, body: public_json, status: instance_double(HTTP::Response::Status, success?: true)) }

  before do
    purl_url = 'https://purl.stanford.edu/x.json'
    allow(described_class.client).to receive(:get).with(purl_url).and_return(public_json_response)
  end

  describe '#published' do
    it 'uses the modified date from the public Cocina' do
      expect(object.published).to eq('2021-05-26T23:52:08.000+00:00')
    end
  end

  context 'when the object is not in PURL' do
    let(:public_json_response) { instance_double(HTTP::Response, body: 'Not Found', status: instance_double(HTTP::Response::Status, success?: false)) }

    it 'has no published date or files' do
      expect(object.published).to be_nil
      expect(object.ocr_files.to_a).to be_empty
    end
  end

  describe '#file_sets' do
    it 'extracts the file sets from the structural metadata' do
      expect(object.file_sets.length).to eq 3
    end
  end

  describe '#ocr_files' do
    it 'has transcription files that are potentially OCR' do
      expect(object.ocr_files.map(&:filename)).to eq ['y.txt']
    end

    it 'excludes files that are too large or not a text format' do
      expect(object.ocr_files.map(&:filename)).not_to include('oversize.txt', 'z.pdf', 'y.jp2')
    end

    it 'gives each file the IIIF canvas identifier of its file set' do
      expect(object.ocr_files.first.resource_id).to eq 'cocina-fileSet-x-y'
    end

    context 'with file set identifiers in other forms' do
      subject(:object) { described_class.new('hx163dc5225') }

      let(:public_json) do
        {
          modified: '2021-05-26T23:52:08.000+00:00',
          structural: {
            contains: [
              'hx163dc5225_31',
              'https://cocina.sul.stanford.edu/fileSet/hx163dc5225-http://cocina.sul.stanford.edu/fileSet/480c6d41-458d-4049'
            ].map do |id|
              { externalIdentifier: id,
                structural: { contains: [{ filename: 'a.txt', hasMimeType: 'text/plain', use: 'transcription', size: 1 }] } }
            end
          }
        }.to_json
      end

      before do
        allow(described_class.client).to receive(:get).with('https://purl.stanford.edu/hx163dc5225.json').and_return(public_json_response)
      end

      it 'generates the same canvas identifiers as PURL' do
        expect(object.ocr_files.map(&:resource_id)).to eq %w[
          cocina-fileSet-hx163dc5225-hx163dc5225_31
          cocina-fileSet-hx163dc5225-480c6d41-458d-4049
        ]
      end
    end
  end

  describe '#to_solr' do
    let(:ocr_text) { 'text text text' }
    let(:ocr_response) { instance_double(HTTP::Response, body: ocr_text, status: instance_double(HTTP::Response::Status, success?: true)) }

    before do
      stacks_url = 'https://stacks.stanford.edu/file/x/y.txt'
      mock_client = double
      allow(mock_client).to receive(:get).with(stacks_url).and_return(ocr_response)

      allow(PurlObject::File).to receive(:client).and_return(mock_client)
    end

    it 'creates an indexable hash of OCR content' do
      expect(object.to_solr).to include id: 'x/cocina-fileSet-x-y/y.txt',
                                        druid: 'x',
                                        resource_id: 'cocina-fileSet-x-y',
                                        filename: 'y.txt',
                                        ocrtext: ['text text text']
    end

    it 'indexes the published date' do
      expect(object.to_solr).to include id: 'x',
                                        druid: 'x',
                                        published: '2021-05-26T23:52:08.000+00:00',
                                        resource_id: 'druid'
    end

    context 'with a file without content on stacks' do
      let(:ocr_response) { instance_double(HTTP::Response, status: instance_double(HTTP::Response::Status, success?: false)) }

      before do
        stacks_url = 'https://stacks.stanford.edu/file/x/y.txt'
        mock_client = double
        allow(mock_client).to receive(:get).with(stacks_url).and_return(ocr_response)

        allow(PurlObject::File).to receive(:client).and_return(mock_client)
      end

      it 'does nothing' do
        expect(object.to_solr.to_a.length).to eq 1
      end
    end
  end
end
