class Sanitize
  module Config
    # コメントやメモの一覧用。style 要素・属性と id を許可すると、
    # ページ全体を覆う偽の画面を表示できてしまうため、RELAXED は使わない
    COMMENT = {
      elements: %w(a b blockquote br code del em i li ol p pre s strong u ul),

      attributes: {
        'a' => %w(href title)
      },

      add_attributes: {
        'a' => { 'rel' => 'nofollow noopener' }
      },

      protocols: {
        'a' => { 'href' => ['http', 'https', 'mailto', :relative] }
      }
    }

    CARD = {
      elements: %w(
        a br li ol ul u i b div
      ),

      attributes: {
        :all => %w(class id),
        'a'  => %w(href target)
      },

      protocols: {
        'a'  => { 'href' => ['http', 'https', 'mailto', :relative] }
      }
    }
  end
end
