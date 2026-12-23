# frozen_string_literal: true

FactoryBot.define do
  factory :newsletter do
    body { Faker::Lorem.paragraph }

    trait :with_picture do
      after(:build) do |newsletter|
        newsletter.picture.attach(
          io: File.open('spec/fixtures/files/default.png'),
          filename: 'default.png',
        )
      end
    end
  end
end
