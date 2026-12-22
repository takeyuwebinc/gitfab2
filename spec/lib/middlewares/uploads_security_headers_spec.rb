# frozen_string_literal: true

describe Middlewares::UploadsSecurityHeaders do
  let(:app) { ->(_env) { [200, { 'Content-Type' => 'text/html' }, ['ok']] } }
  let(:middleware) { described_class.new(app) }

  def headers_for(path)
    _status, headers, _body = middleware.call('PATH_INFO' => path)
    headers
  end

  it 'uploads 配下のファイルに sandbox と nosniff を付ける' do
    headers = headers_for('/uploads/attachment/content/1/evil.html')
    expect(headers['X-Content-Type-Options']).to eq 'nosniff'
    expect(headers['Content-Security-Policy']).to eq 'sandbox'
  end

  it 'エンコードや .. を含むパスも正規化して判定する' do
    expect(headers_for('/%75ploads/evil.svg')['Content-Security-Policy']).to eq 'sandbox'
    expect(headers_for('/assets/../uploads/evil.svg')['Content-Security-Policy']).to eq 'sandbox'
  end

  it 'PDF には CSP を付けない' do
    headers = headers_for('/uploads/doc.pdf')
    expect(headers['X-Content-Type-Options']).to eq 'nosniff'
    expect(headers).not_to have_key('Content-Security-Policy')
  end

  it 'uploads 以外にはヘッダーを付けない' do
    headers = headers_for('/assets/application.js')
    expect(headers).not_to have_key('X-Content-Type-Options')
    expect(headers).not_to have_key('Content-Security-Policy')
  end
end
