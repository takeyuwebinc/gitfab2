# 利用者がアップロードしたファイル（HTML・SVG など）に含まれるスクリプトを、
# fabble.cc の権限で実行させないためのヘッダーを付与する。
# 既に保存済みのファイルにも効く。img タグでの SVG 表示には影響しない。
module Middlewares
  class UploadsSecurityHeaders
    def initialize(app)
      @app = app
    end

    def call(env)
      status, headers, body = @app.call(env)
      path = normalized_path(env)
      if path.start_with?('/uploads/')
        headers['X-Content-Type-Options'] = 'nosniff'
        # Chrome は sandbox 下で PDF を表示できない。PDF はサイトの権限でスクリプトを実行しない
        headers['Content-Security-Policy'] = 'sandbox' unless path.downcase.end_with?('.pdf')
      end
      [status, headers, body]
    end

    private

      # ActionDispatch::Static と同じく、%エンコードや .. を解決してから判定する
      def normalized_path(env)
        Rack::Utils.clean_path_info(Rack::Utils.unescape_path(env['PATH_INFO'].to_s))
      rescue ArgumentError
        ''
      end
  end
end
