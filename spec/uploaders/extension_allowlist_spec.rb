# frozen_string_literal: true

describe 'アップロードの拡張子制限' do
  let(:image_path) { Rails.root.join('spec', 'fixtures', 'files', 'images', 'image.jpg') }

  it 'Figure は画像以外の拡張子を受け付けない' do
    figure = FactoryBot.build(:figure)
    upload = Rack::Test::UploadedFile.new(image_path, 'text/html', original_filename: 'evil.html')
    figure.content = upload
    expect(figure).not_to be_valid
    expect(figure.errors[:content].join).to include('not allowed to upload')
  end

  it 'Avatar は SVG を受け付けない' do
    user = FactoryBot.build(:user)
    upload = Rack::Test::UploadedFile.new(image_path, 'image/svg+xml', original_filename: 'evil.svg')
    user.avatar = upload
    expect(user).not_to be_valid
    expect(user.errors[:avatar].join).to include('not allowed to upload')
  end
end
