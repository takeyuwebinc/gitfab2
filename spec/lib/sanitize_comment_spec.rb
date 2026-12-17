# frozen_string_literal: true

describe 'Sanitize::Config::COMMENT' do
  it 'スタイルの注入を取り除き、リンクは残す' do
    html = '<style>body{display:none}</style><b style="position:fixed">a</b><a href="https://example.com">l</a><a href="javascript:x">j</a>'
    result = Sanitize.clean(html, Sanitize::Config::COMMENT)
    expect(result).not_to match(/<style|position|javascript:/)
    expect(result).to include('href="https://example.com"')
  end
end
