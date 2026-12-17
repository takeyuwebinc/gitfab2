# frozen_string_literal: true

describe Figure do
  it 'YouTube の埋め込み URL だけを返す' do
    ok = 'https://www.youtube.com/embed/abcDEF_-123'
    expect(Figure.new(link: ok).embed_link).to eq ok
    ['javascript:alert(1)', "javascript:alert(1)//\n#{ok}", 'https://example.com/embed/a', nil].each do |link|
      expect(Figure.new(link: link).embed_link).to be_nil
    end
  end
end
