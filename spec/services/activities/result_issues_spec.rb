# frozen_string_literal: true

RSpec.describe Activities::ResultIssues, type: :service do
  subject(:issues) { described_class.call(activity.results.includes(:athlete).to_a) }

  let(:activity) { create(:activity, published: false) }

  def add_result(position, minutes, athlete: nil)
    create(:result, activity: activity, athlete: athlete, position: position, total_time: minutes&.minutes)
  end

  it 'returns no issues for a consistent protocol' do
    add_result(1, 20)
    add_result(2, 20)
    add_result(3, 21)

    expect(issues).to eq({})
  end

  it 'marks the first result when the protocol does not start from position 1' do
    first = add_result(3, 20)
    add_result(4, 21)

    expect(issues).to eq(first.id => ['position_gap'])
  end

  it 'detects a missing time and ignores it for time order' do
    add_result(1, 20)
    missing = add_result(2, nil)
    add_result(3, 21)

    expect(issues).to eq(missing.id => ['missing_time'])
  end

  it 'detects an athlete without name or gender' do
    result = add_result(1, 20, athlete: create(:athlete, gender: nil))

    expect(issues).to eq(result.id => ['incomplete_athlete'])
  end

  it 'marks a result faster than the previous one' do
    add_result(1, 20)
    add_result(2, 25)
    fast = add_result(3, 22)
    add_result(4, 26)

    expect(issues).to eq(fast.id => ['time_order'])
  end

  it 'compares with the previous result that has time' do
    add_result(1, 20)
    add_result(2, nil)
    fast = add_result(3, 19)

    expect(issues).to include(fast.id => ['time_order'])
  end

  it { is_expected.to eq({}) }

  it 'detects a gap in positions' do
    add_result(1, 20)
    after_gap = add_result(5, 21)

    expect(issues).to eq(after_gap.id => ['position_gap'])
  end
end
