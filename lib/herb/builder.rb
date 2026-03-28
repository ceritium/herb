# frozen_string_literal: true

module Herb
  class Builder
    ZERO_LOCATION = Location.from(0, 0, 0, 0) #: Location
    ZERO_RANGE = Range.from(0, 0) #: Range

    # Build a DocumentNode using the block DSL.
    #
    #   doc = Herb::Builder.build do |b|
    #     b.element("div", class: "container") do |div|
    #       div.text("Hello ")
    #       div.erb_output("@user.name")
    #     end
    #   end
    #
    #: { (Builder) -> void } -> Herb::AST::DocumentNode
    def self.build(&block)
      builder = new
      yield builder
      create_document(builder.children)
    end

    # Build a fragment (array of nodes) without wrapping in DocumentNode.
    #: { (Builder) -> void } -> Array[Herb::AST::Node]
    def self.fragment(&block)
      builder = new
      yield builder
      builder.children
    end

    attr_reader :children #: Array[Herb::AST::Node]

    def initialize
      @children = [] #: Array[Herb::AST::Node]
    end

    # --- High-level DSL methods ---

    # Create an HTML element with optional attributes and body.
    #: (String, ?Hash[String | Symbol, String | nil], ?void: bool) ?{ (Builder) -> void } -> Herb::AST::HTMLElementNode
    def element(tag_name, attributes = {}, **kwargs, &block)
      void = kwargs.delete(:void) || false
      attributes = attributes.merge(kwargs)
      body = if block && !void
               sub = Builder.new
               yield sub
               sub.children
             else
               []
             end

      node = self.class.create_element(tag_name, attributes: attributes, body: body, void: void)
      @children << node
      node
    end

    # Create an HTML text node.
    #: (String) -> Herb::AST::HTMLTextNode
    def text(content)
      node = self.class.create_text(content)
      @children << node
      node
    end

    # Create a literal node.
    #: (String) -> Herb::AST::LiteralNode
    def literal(content)
      node = self.class.create_literal(content)
      @children << node
      node
    end

    # Create an ERB output tag (<%= ... %>).
    #: (String) -> Herb::AST::ERBContentNode
    def erb_output(code)
      node = self.class.create_erb_content(code, opening: "<%=", closing: "%>")
      @children << node
      node
    end

    # Create an ERB code tag (<% ... %>).
    #: (String) -> Herb::AST::ERBContentNode
    def erb_code(code)
      node = self.class.create_erb_content(code, opening: "<%", closing: "%>")
      @children << node
      node
    end

    # Create an ERB comment tag (<%# ... %>).
    #: (String) -> Herb::AST::ERBContentNode
    def erb_comment(code)
      node = self.class.create_erb_content(code, opening: "<%#", closing: "%>")
      @children << node
      node
    end

    # Create an HTML comment node (<!-- ... -->).
    #: (String) -> Herb::AST::HTMLCommentNode
    def html_comment(content)
      node = self.class.create_html_comment(content)
      @children << node
      node
    end

    # Create a whitespace node.
    #: (?String) -> Herb::AST::WhitespaceNode
    def whitespace(value = " ")
      node = self.class.create_whitespace(value)
      @children << node
      node
    end

    # Create a newline literal node.
    #: () -> Herb::AST::LiteralNode
    def newline
      literal("\n")
    end

    # Append a pre-built node.
    #: (Herb::AST::Node) -> void
    def append(node)
      @children << node
    end

    # --- Low-level factory methods (class-level, stateless) ---

    #: (String | Symbol, String) -> Herb::Token
    def self.create_token(type, value)
      Token.new(value.to_s.dup, ZERO_RANGE, ZERO_LOCATION, type.to_s)
    end

    #: (Array[Herb::AST::Node]) -> Herb::AST::DocumentNode
    def self.create_document(children = [])
      AST::DocumentNode.new("DocumentNode", ZERO_LOCATION, [], children, nil, nil)
    end

    #: (String, ?attributes: Hash[String | Symbol, String | nil], ?body: Array[Herb::AST::Node], ?void: bool) -> Herb::AST::HTMLElementNode
    def self.create_element(tag_name, attributes: {}, body: [], void: false)
      attr_nodes = build_attributes(attributes)
      tag_name_token = create_token(:tag_name, tag_name)

      open_tag = create_open_tag(tag_name, attributes: attr_nodes, void: void)

      close_tag = if void
                    nil
                  else
                    create_close_tag(tag_name)
                  end

      AST::HTMLElementNode.new(
        "HTMLElementNode", ZERO_LOCATION, [],
        open_tag,
        tag_name_token,
        body,
        close_tag,
        void,
        ""
      )
    end

    #: (String, ?attributes: Array[Herb::AST::HTMLAttributeNode], ?void: bool) -> Herb::AST::HTMLOpenTagNode
    def self.create_open_tag(tag_name, attributes: [], void: false)
      closing = void ? " />" : ">"

      # Interleave whitespace before each attribute (matches parsed AST structure)
      children = attributes.flat_map { |attr| [create_whitespace(" "), attr] }

      AST::HTMLOpenTagNode.new(
        "HTMLOpenTagNode", ZERO_LOCATION, [],
        create_token(:tag_opening, "<"),
        create_token(:tag_name, tag_name),
        create_token(:tag_closing, closing),
        children,
        void
      )
    end

    #: (String) -> Herb::AST::HTMLCloseTagNode
    def self.create_close_tag(tag_name)
      AST::HTMLCloseTagNode.new(
        "HTMLCloseTagNode", ZERO_LOCATION, [],
        create_token(:tag_opening, "</"),
        create_token(:tag_name, tag_name),
        [],
        create_token(:tag_closing, ">")
      )
    end

    #: (String, ?String | nil) -> Herb::AST::HTMLAttributeNode
    def self.create_attribute(name, value = nil)
      name_node = create_attribute_name(name)

      if value.nil?
        # Boolean attribute (no value)
        AST::HTMLAttributeNode.new(
          "HTMLAttributeNode", ZERO_LOCATION, [],
          name_node,
          nil,
          nil
        )
      else
        equals_token = create_token(:equals, "=")
        value_node = create_attribute_value(value)

        AST::HTMLAttributeNode.new(
          "HTMLAttributeNode", ZERO_LOCATION, [],
          name_node,
          equals_token,
          value_node
        )
      end
    end

    #: (String) -> Herb::AST::HTMLAttributeNameNode
    def self.create_attribute_name(name)
      name_literal = AST::LiteralNode.new("LiteralNode", ZERO_LOCATION, [], name.to_s.dup)

      AST::HTMLAttributeNameNode.new(
        "HTMLAttributeNameNode", ZERO_LOCATION, [],
        [name_literal]
      )
    end

    #: (String, ?quote: String) -> Herb::AST::HTMLAttributeValueNode
    def self.create_attribute_value(value, quote: '"')
      value_literal = AST::LiteralNode.new("LiteralNode", ZERO_LOCATION, [], value.to_s.dup)

      AST::HTMLAttributeValueNode.new(
        "HTMLAttributeValueNode", ZERO_LOCATION, [],
        create_token(:quote, quote),
        [value_literal],
        create_token(:quote, quote),
        true
      )
    end

    #: (String, ?opening: String, ?closing: String) -> Herb::AST::ERBContentNode
    def self.create_erb_content(code, opening: "<%=", closing: "%>")
      AST::ERBContentNode.new(
        "ERBContentNode", ZERO_LOCATION, [],
        create_token(:erb_opening, opening),
        create_token(:erb_content, " #{code} "),
        create_token(:erb_closing, closing),
        nil,   # analyzed_ruby
        false, # parsed
        false, # valid
        nil    # prism_node
      )
    end

    #: (String) -> Herb::AST::HTMLTextNode
    def self.create_text(content)
      AST::HTMLTextNode.new("HTMLTextNode", ZERO_LOCATION, [], content.dup)
    end

    #: (String) -> Herb::AST::LiteralNode
    def self.create_literal(content)
      AST::LiteralNode.new("LiteralNode", ZERO_LOCATION, [], content.dup)
    end

    #: (String) -> Herb::AST::HTMLCommentNode
    def self.create_html_comment(content)
      content_literal = AST::LiteralNode.new("LiteralNode", ZERO_LOCATION, [], content.dup)

      AST::HTMLCommentNode.new(
        "HTMLCommentNode", ZERO_LOCATION, [],
        create_token(:comment_start, "<!--"),
        [content_literal],
        create_token(:comment_end, "-->")
      )
    end

    #: (?String) -> Herb::AST::WhitespaceNode
    def self.create_whitespace(value = " ")
      AST::WhitespaceNode.new(
        "WhitespaceNode", ZERO_LOCATION, [],
        create_token(:whitespace, value)
      )
    end

    # Build an array of HTMLAttributeNode from a hash.
    #: (Hash[String | Symbol, String | nil]) -> Array[Herb::AST::HTMLAttributeNode]
    def self.build_attributes(hash)
      hash.map { |name, value| create_attribute(name.to_s, value) }
    end
  end
end
