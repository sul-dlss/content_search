# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Search' do
  let(:search) do
    instance_double(Search, id: 'x',
                            q: 'y',
                            num_found: 10,
                            rows: 10,
                            start: 0,
                            highlights: { 'x/y/z' => ['some <em>highlighted</em> text'] })
  end

  describe 'GET /' do
    it 'is a success' do
      get '/'
      expect(response).to be_successful
    end
  end

  describe 'GET /:id/search' do
    before do
      allow(Search).to receive(:new).with('x', q: 'y').and_return(search)
    end

    context 'without required parameters' do
      it 'renders a 400 Bad Request error' do
        get '/x/search'
        expect(response).to have_http_status(:bad_request)
      end
    end

    it 'executes a search and transforms it into a content search response' do
      get '/x/search', params: { q: 'y', motivation: 'painting' }

      expect(response.parsed_body).to include '@context' => ['http://iiif.io/api/presentation/2/context.json',
                                                             'http://iiif.io/api/search/1/context.json'],
                                              '@id' => 'http://www.example.com/x/search?q=y&motivation=painting',
                                              '@type' => 'sc:AnnotationList',
                                              'within' => include('ignored' => ['motivation'])
    end

    it 'allows cross-origin requests' do
      get '/x/search', params: { q: 'y' }

      expect(response.headers['Access-Control-Allow-Origin']).to eq '*'
    end

    it 'includes resources for every hit' do
      get '/x/search', params: { q: 'y' }

      expect(response.parsed_body['resources']).to include '@id' => 'https://purl.stanford.edu/x/iiif/canvas/y/text/at/0,0,0,0',
                                                           '@type' => 'oa:Annotation',
                                                           'motivation' => 'sc:painting',
                                                           'resource' => {
                                                             '@type' => 'cnt:ContentAsText',
                                                             'chars' => 'highlighted'
                                                           },
                                                           'on' => 'https://purl.stanford.edu/x/iiif/canvas/y#xywh=0,0,0,0'
    end
  end
end
