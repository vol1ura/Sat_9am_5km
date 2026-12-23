# frozen_string_literal: true

RSpec.describe Newsletter do
  it { is_expected.not_to be_valid }

  it 'is valid with body' do
    expect(build(:newsletter)).to be_valid
  end
end
