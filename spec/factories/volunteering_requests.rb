# frozen_string_literal: true

FactoryBot.define do
  factory :volunteering_request do
    role { 'marshal' }
    status { :pending }
    athlete
    activity { association(:activity, published: false, date: Date.tomorrow) }

    trait :accepted do
      status { :accepted }
    end

    trait :rejected do
      status { :rejected }
    end
  end
end
