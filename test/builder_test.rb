# frozen_string_literal: true

require_relative "test_helper"

class BuilderTest < Minitest::Spec
  describe "Herb::Builder" do
    describe ".create_token" do
      test "creates a token with given type and value" do
        token = Herb::Builder.create_token(:tag_name, "div")

        assert_equal "div", token.value
        assert_equal "tag_name", token.type
      end
    end

    describe ".create_literal" do
      test "creates a LiteralNode" do
        node = Herb::Builder.create_literal("hello")

        assert_instance_of Herb::AST::LiteralNode, node
        assert_equal "hello", node.content
      end
    end

    describe ".create_text" do
      test "creates an HTMLTextNode" do
        node = Herb::Builder.create_text("some text")

        assert_instance_of Herb::AST::HTMLTextNode, node
        assert_equal "some text", node.content
      end
    end

    describe ".create_attribute" do
      test "creates attribute with name and value" do
        attr = Herb::Builder.create_attribute("class", "container")

        assert_instance_of Herb::AST::HTMLAttributeNode, attr
        assert_instance_of Herb::AST::HTMLAttributeNameNode, attr.name
        assert_equal "=", attr.equals.value
        assert_instance_of Herb::AST::HTMLAttributeValueNode, attr.value
        assert attr.value.quoted
      end

      test "creates boolean attribute (no value)" do
        attr = Herb::Builder.create_attribute("disabled")

        assert_instance_of Herb::AST::HTMLAttributeNode, attr
        assert_nil attr.equals
        assert_nil attr.value
      end
    end

    describe ".create_erb_content" do
      test "creates ERB output node" do
        node = Herb::Builder.create_erb_content("@user.name", opening: "<%=", closing: "%>")

        assert_instance_of Herb::AST::ERBContentNode, node
        assert_equal "<%=", node.tag_opening.value
        assert_equal " @user.name ", node.content.value
        assert_equal "%>", node.tag_closing.value
      end

      test "creates ERB code node" do
        node = Herb::Builder.create_erb_content("if true", opening: "<%", closing: "%>")

        assert_equal "<%", node.tag_opening.value
      end
    end

    describe ".create_element" do
      test "creates a simple element" do
        element = Herb::Builder.create_element("div")

        assert_instance_of Herb::AST::HTMLElementNode, element
        assert_equal "div", element.tag_name.value
        refute element.is_void
        assert_instance_of Herb::AST::HTMLOpenTagNode, element.open_tag
        assert_instance_of Herb::AST::HTMLCloseTagNode, element.close_tag
      end

      test "creates element with attributes" do
        element = Herb::Builder.create_element("div", attributes: { class: "foo", id: "bar" })

        # children include whitespace nodes before each attribute
        attrs = element.open_tag.children.select { |c| c.is_a?(Herb::AST::HTMLAttributeNode) }
        assert_equal 2, attrs.length
      end

      test "creates void element" do
        element = Herb::Builder.create_element("img", attributes: { src: "pic.jpg" }, void: true)

        assert element.is_void
        assert_nil element.close_tag
        assert_equal " />", element.open_tag.tag_closing.value
      end

      test "creates element with body" do
        text = Herb::Builder.create_text("hello")
        element = Herb::Builder.create_element("p", body: [text])

        assert_equal 1, element.body.length
        assert_instance_of Herb::AST::HTMLTextNode, element.body.first
      end
    end

    describe ".create_document" do
      test "creates a DocumentNode" do
        doc = Herb::Builder.create_document([])

        assert_instance_of Herb::AST::DocumentNode, doc
        assert_equal [], doc.children
      end
    end

    describe ".create_html_comment" do
      test "creates an HTMLCommentNode" do
        node = Herb::Builder.create_html_comment(" a comment ")

        assert_instance_of Herb::AST::HTMLCommentNode, node
        assert_equal "<!--", node.comment_start.value
        assert_equal "-->", node.comment_end.value
      end
    end

    describe ".create_whitespace" do
      test "creates a WhitespaceNode" do
        node = Herb::Builder.create_whitespace(" ")

        assert_instance_of Herb::AST::WhitespaceNode, node
        assert_equal " ", node.value.value
      end
    end

    describe ".build DSL" do
      test "builds a document with nested elements" do
        doc = Herb::Builder.build do |b|
          b.element("div", class: "container") do |div|
            div.text("Hello ")
            div.erb_output("@user.name")
          end
        end

        assert_instance_of Herb::AST::DocumentNode, doc
        assert_equal 1, doc.children.length

        element = doc.children.first
        assert_instance_of Herb::AST::HTMLElementNode, element
        assert_equal "div", element.tag_name.value

        assert_equal 2, element.body.length
        assert_instance_of Herb::AST::HTMLTextNode, element.body[0]
        assert_instance_of Herb::AST::ERBContentNode, element.body[1]
      end

      test "builds with multiple sibling elements" do
        doc = Herb::Builder.build do |b|
          b.element("h1") do |h1|
            h1.text("Title")
          end
          b.element("p") do |p|
            p.text("Body")
          end
        end

        assert_equal 2, doc.children.length
      end

      test "builds with erb_code and erb_comment" do
        doc = Herb::Builder.build do |b|
          b.erb_comment("TODO: fix this")
          b.erb_code("if @show")
          b.element("span") do |span|
            span.text("visible")
          end
          b.erb_code("end")
        end

        assert_equal 4, doc.children.length
        assert_instance_of Herb::AST::ERBContentNode, doc.children[0]
        assert_equal "<%#", doc.children[0].tag_opening.value
      end

      test "builds void elements" do
        doc = Herb::Builder.build do |b|
          b.element("br", void: true)
          b.element("img", { src: "pic.jpg" }, void: true)
        end

        assert_equal 2, doc.children.length
        assert doc.children[0].is_void
        assert_nil doc.children[0].close_tag
      end

      test "builds with html_comment" do
        doc = Herb::Builder.build do |b|
          b.html_comment(" comment ")
        end

        assert_equal 1, doc.children.length
        assert_instance_of Herb::AST::HTMLCommentNode, doc.children.first
      end

      test "builds with newline and whitespace" do
        doc = Herb::Builder.build do |b|
          b.newline
          b.whitespace("  ")
        end

        assert_equal 2, doc.children.length
        assert_instance_of Herb::AST::LiteralNode, doc.children[0]
        assert_equal "\n", doc.children[0].content
        assert_instance_of Herb::AST::WhitespaceNode, doc.children[1]
      end

      test "builds with append for pre-built nodes" do
        pre_built = Herb::Builder.create_text("pre-built")

        doc = Herb::Builder.build do |b|
          b.append(pre_built)
        end

        assert_equal 1, doc.children.length
        assert_equal "pre-built", doc.children.first.content
      end
    end

    describe ".fragment" do
      test "returns array of nodes without document wrapper" do
        nodes = Herb::Builder.fragment do |b|
          b.text("hello")
          b.text("world")
        end

        assert_instance_of Array, nodes
        assert_equal 2, nodes.length
      end
    end

    describe "visitor compatibility" do
      test "built nodes are accepted by visitors" do
        doc = Herb::Builder.build do |b|
          b.element("div") do |div|
            div.text("hello")
          end
        end

        # Should not raise
        visitor = Herb::Visitor.new
        visitor.visit(doc)
      end
    end
  end
end
