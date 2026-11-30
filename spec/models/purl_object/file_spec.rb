# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PurlObject::File do
  subject(:purl_file) { described_class.new('somedruid', file_xml_fragment) }

  let(:file_xml_fragment) { Nokogiri::XML.parse(xml).root }
  let(:xml) { '<file id="92280263.xml" mimetype="application/xml" size="46424"></file>' }

  describe '#file_url' do
    context 'with a file with a space' do
      let(:xml) { '<file id="Read Me" mimetype="application/xml" size="46424"></file>' }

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
      expect(purl_file.to_solr).to include(id: 'somedruid//92280263.xml', filename: '92280263.xml')
      expect(client).to have_received(:get).once
    end
  end
end
