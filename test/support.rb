# What i18n's tests use of test_declarative and mocha, so that they need minitest only

module Declarative
  def test(name, &block)
    define_method("test_#{name.gsub(/\W+/, '_')}", &block)
  end
end

# object.expects(:name).with(...).returns(value).twice, checked and undone after the test
module Expectations
  class Expectation
    attr_reader :calls

    def initialize(object, name, times)
      @object, @name, @times, @calls = object, name, times, 0
    end

    def with(*args) = tap { @args = args }
    def returns(value) = tap { @value = value }
    def raises(error) = tap { @error = error }
    def never = tap { @times = 0 }
    def twice = tap { @times = 2 }

    def call(args)
      @calls += 1
      raise Minitest::Assertion, "#{@name} was called with #{args.inspect}, not #{@args.inspect}" if @args && @args != args
      raise @error if @error

      @value
    end

    def problem
      "#{@name} was called #{@calls} times, not #{@times}" if @times && @times != @calls
    end

    def install
      expectation = self
      @own = @object.singleton_method(@name) if @object.singleton_methods(false).include?(@name)
      @object.define_singleton_method(@name) { |*args, **options| expectation.call(options.empty? ? args : [*args, options]) }
    end

    def undo
      @object.singleton_class.send(:remove_method, @name)
      @object.define_singleton_method(@name, @own) if @own
    end
  end

  ALL = []

  module Expects
    def expects(name) = Expectations.add(self, name, 1)
    def stubs(name) = Expectations.add(self, name, nil)
  end

  def self.add(object, name, times)
    expectation = Expectation.new(object, name, times)
    expectation.install
    ALL << expectation
    expectation
  end

  def before_teardown
    expectations = ALL.dup
    ALL.clear
    expectations.reverse_each(&:undo)
    expectations.each { |expectation| flunk(expectation.problem) if expectation.problem } if passed?
    super
  end
end

Module.include(Declarative)
Object.include(Expectations::Expects)
