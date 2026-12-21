# frozen_string_literal: true

require 'rbs'

module SigCheck
  extend self

  TAG = /\A@rbs (?<prefix>\*{0,2}|&)(?<name>\w+):\s*(?<type>.+?)\s*(?:--.*)?\z/

  def reopened_data_classes(files)
    files.flat_map { |path, content| declarations(parse(path, content)) }
         .group_by(&:first)
         .flat_map { |name, named| reopens(name, named.map(&:last)) }
  end

  def untyped_tagged_parameters(files)
    files.flat_map do |path, content|
      declarations(parse(path, content)).flat_map do |owner, declaration|
        declaration.members.grep(RBS::AST::Members::MethodDefinition).flat_map { |method| untyped_tags(owner, method) }
      end
    end
  end

  private

  def parse(path, content)
    RBS::Parser.parse_signature(RBS::Buffer.new(name: path, content:)).last
  end

  def declarations(decls, namespace = RBS::Namespace.empty)
    decls.flat_map do |decl|
      case decl
      when RBS::AST::Declarations::Class, RBS::AST::Declarations::Module
        name = decl.name.with_prefix(namespace).relative!
        [[name, decl], *declarations(decl.members, name.to_namespace)]
      else
        []
      end
    end
  end

  def reopens(name, decls)
    data_class = decls.find { |decl| data_class?(decl) }
    return [] unless data_class

    decls.reject { |decl| decl.equal?(data_class) }.map do |decl|
      "#{location(decl)}: declares #{name} again, but #{location(data_class)} declares it `< Data`. " \
        "Steep can't see what a reopened `Data.define` record adds: use a plain class instead, frozen when " \
        'nothing changes, with typed readers and a typed `initialize`.'
    end
  end

  def data_class?(decl)
    decl.is_a?(RBS::AST::Declarations::Class) && decl.super_class&.name&.absolute! == RBS::TypeName.parse('::Data')
  end

  def untyped_tags(owner, method)
    untyped = method.overloads.flat_map { |overload| untyped_parameters(overload.method_type) }.to_h
    names = method.overloads.flat_map { |overload| parameters(overload.method_type.type) }.map(&:first)
    typed_tags(method.comment).filter_map do |tag|
      name = tag[:name].to_sym
      prefix = untyped[tag[:prefix] == '&' || (tag[:prefix].empty? && !names.include?(name)) ? :& : name]
      next unless prefix
      next if prefix == '&' && block_as_tagged?(method, tag)

      "#{location(method)}: #{owner}#{method.kind == :instance ? '#' : '.'}#{method.name} has " \
        "`# @rbs #{tag[:prefix]}#{tag[:name]}: #{tag[:type]}`, but rbs-inline generated `#{tag[:name]}` as " \
        "`untyped`. #{advice(tag, prefix)}"
    end
  end

  def typed_tags(comment)
    return [] unless comment

    tags = comment.string.each_line(chomp: true).filter_map { |line| TAG.match(line) }
    tags.reject { |tag| tag[:type] == 'untyped' || tag[:name] == 'return' }
  end

  def block_as_tagged?(method, tag)
    tagged = tagged_type(tag)
    method.overloads.filter_map { |overload| overload.method_type.block }.any? { |block| block.type == tagged }
  end

  def untyped_parameters(method_type)
    block = method_type.block
    untyped_block = block && block.type.is_a?(RBS::Types::UntypedFunction) ? [[:&, '&']] : []
    function_parameters(method_type.type) + untyped_block
  end

  def function_parameters(function)
    parameters(function).filter_map { |name, prefix, param| [name, prefix] if param.type.is_a?(RBS::Types::Bases::Any) }
  end

  def parameters(function)
    return [] if function.is_a?(RBS::Types::UntypedFunction)

    positionals = function.required_positionals + function.optional_positionals + function.trailing_positionals
    keywords = function.required_keywords.merge(function.optional_keywords)
    rests = { '*' => function.rest_positionals, '**' => function.rest_keywords }
    positionals.map { |param| [param.name, '', param] } +
      keywords.map { |name, param| [name, '', param] } +
      rests.filter_map { |prefix, param| [param.name, prefix, param] if param }
  end

  def advice(tag, prefix)
    if tag[:prefix] != prefix
      "Write the tag as `# @rbs #{prefix}#{tag[:name]}: #{tag[:type]}`."
    elsif tag[:name].start_with?('_')
      'rbs-inline ignores a tag whose name starts with `_`: give the method the whole-method form, ' \
        '`# @rbs (String _name) -> void`.'
    elsif !tagged_type(tag)
      "`#{tag[:type]}` isn't valid RBS: fix the type."
    else
      "rbs-inline reads `#{tag[:name]}` in a tag as a keyword: rename the parameter."
    end
  end

  def tagged_type(tag)
    if tag[:prefix] == '&'
      RBS::Parser.parse_method_type(tag[:type].delete_prefix('?'))&.type
    else
      RBS::Parser.parse_type(tag[:type])
    end
  rescue RBS::ParsingError
    nil
  end

  def location(node)
    "#{node.location.buffer.name}:#{node.location.start_line}"
  end
end
