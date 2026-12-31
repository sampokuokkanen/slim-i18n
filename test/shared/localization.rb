module I18n
  module Tests
    module Localization
      autoload :Date,     'shared/localization/date'
      autoload :DateTime, 'shared/localization/date_time'
      autoload :Time,     'shared/localization/time'
      autoload :Procs,    'shared/localization/procs'

      def self.included(base)
        base.class_eval do
          include I18n::Tests::Localization::Date
          include I18n::Tests::Localization::DateTime
          include I18n::Tests::Localization::Procs
          include I18n::Tests::Localization::Time
        end
      end
    end
  end
end