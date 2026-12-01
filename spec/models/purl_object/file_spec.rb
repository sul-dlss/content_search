# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PurlObject::File do
  subject(:purl_file) { described_class.new('somedruid', file_json, resource_id: 'cocina-fileSet-somedruid-1') }

  let(:file_json) { { 'filename' => '92280263.xml', 'hasMimeType' => 'application/xml', 'size' => 46_424 } }

  describe '#file_url' do
    context 'with a file with a space' do
      let(:file_json) { { 'filename' => 'Read Me', 'hasMimeType' => 'application/xml', 'size' => 46_424 } }

      it 'URI escapes the file name' do
        expect(purl_file.file_url).to eq 'https://stacks.stanford.edu/file/somedruid/Read+Me'
      end
    end
  end

  describe '#to_solr' do
    let(:client) { instance_double(HTTP::Client) }
    let(:success) { instance_double(HTTP::Response, status: instance_double(HTTP::Response::Status, success?: true), body: '<alto></alto>') }
    let(:failure) { instance_double(HTTP::Response, status: instance_double(HTTP::Response::Status, success?: false)) }

    before do
      allow(described_class).to receive(:client).and_return(client)
      allow(client).to receive(:get).and_return(success, failure)
    end

    it 'fetches the content only once' do
      expect(purl_file.to_solr).to include(id: 'somedruid/cocina-fileSet-somedruid-1/92280263.xml', filename: '92280263.xml')
      expect(client).to have_received(:get).once
    end
  end
end
