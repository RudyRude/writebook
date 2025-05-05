# frozen_string_literal: true

FactoryBot.define do
  factory :export do
    association :book
    association :user
    format { %w[pdf epub markdown html].sample }
    file_path { "#{Rails.root}/tmp/exports/#{SecureRandom.uuid}.#{format}" }
    status { :completed }
    
    trait :pdf do
      format { 'pdf' }
      file_path { "#{Rails.root}/tmp/exports/#{SecureRandom.uuid}.pdf" }
    end
    
    trait :epub do
      format { 'epub' }
      file_path { "#{Rails.root}/tmp/exports/#{SecureRandom.uuid}.epub" }
    end
    
    trait :markdown do
      format { 'markdown' }
      file_path { "#{Rails.root}/tmp/exports/#{SecureRandom.uuid}.zip" }
    end
    
    trait :html do
      format { 'html' }
      file_path { "#{Rails.root}/tmp/exports/#{SecureRandom.uuid}.zip" }
    end
    
    trait :pending do
      status { :pending }
      file_path { nil }
    end
    
    trait :failed do
      status { :failed }
      file_path { nil }
      error_message { "Export failed due to an error" }
    end
    
    # Create the export file
    after(:create) do |export|
      if export.file_path.present? && export.status == 'completed'
        FileUtils.mkdir_p(File.dirname(export.file_path))
        File.write(export.file_path, "Test export content")
      end
    end
  end
end