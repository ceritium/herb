# frozen_string_literal: true

require_relative "test_helper"

class PrinterTest < Minitest::Spec
  describe "Herb::Printer" do
    describe "synthetic nodes (Builder → Printer)" do
      test "prints a simple element" do
        doc = Herb::Builder.build do |b|
          b.element("div") do |div|
            div.text("hello")
          end
        end

        assert_equal "<div>hello</div>", Herb::Printer.print(doc)
      end

      test "prints element with attributes" do
        doc = Herb::Builder.build do |b|
          b.element("div", class: "container", id: "main") do |div|
            div.text("content")
          end
        end

        assert_equal '<div class="container" id="main">content</div>', Herb::Printer.print(doc)
      end

      test "prints void element" do
        doc = Herb::Builder.build do |b|
          b.element("br", void: true)
        end

        assert_equal "<br />", Herb::Printer.print(doc)
      end

      test "prints void element with attributes" do
        doc = Herb::Builder.build do |b|
          b.element("img", { src: "pic.jpg", alt: "photo" }, void: true)
        end

        assert_equal '<img src="pic.jpg" alt="photo" />', Herb::Printer.print(doc)
      end

      test "prints ERB output" do
        doc = Herb::Builder.build do |b|
          b.erb_output("@user.name")
        end

        assert_equal "<%= @user.name %>", Herb::Printer.print(doc)
      end

      test "prints ERB code" do
        doc = Herb::Builder.build do |b|
          b.erb_code("if @show")
        end

        assert_equal "<% if @show %>", Herb::Printer.print(doc)
      end

      test "prints ERB comment" do
        doc = Herb::Builder.build do |b|
          b.erb_comment("TODO")
        end

        assert_equal "<%# TODO %>", Herb::Printer.print(doc)
      end

      test "prints HTML comment" do
        doc = Herb::Builder.build do |b|
          b.html_comment(" comment ")
        end

        assert_equal "<!-- comment -->", Herb::Printer.print(doc)
      end

      test "prints nested elements" do
        doc = Herb::Builder.build do |b|
          b.element("div", class: "outer") do |div|
            div.element("span", class: "inner") do |span|
              span.text("nested")
            end
          end
        end

        assert_equal '<div class="outer"><span class="inner">nested</span></div>', Herb::Printer.print(doc)
      end

      test "prints mixed content" do
        doc = Herb::Builder.build do |b|
          b.element("p") do |p|
            p.text("Hello, ")
            p.erb_output("@name")
            p.text("!")
          end
        end

        assert_equal "<p>Hello, <%= @name %>!</p>", Herb::Printer.print(doc)
      end

      test "prints boolean attribute" do
        doc = Herb::Builder.build do |b|
          b.element("input", { type: "text", disabled: nil }, void: true)
        end

        assert_equal '<input type="text" disabled />', Herb::Printer.print(doc)
      end

      test "prints multiple sibling elements" do
        doc = Herb::Builder.build do |b|
          b.element("h1") { |h| h.text("Title") }
          b.element("p") { |p| p.text("Body") }
        end

        assert_equal "<h1>Title</h1><p>Body</p>", Herb::Printer.print(doc)
      end

      test "prints whitespace and newlines" do
        doc = Herb::Builder.build do |b|
          b.text("before")
          b.newline
          b.text("after")
        end

        assert_equal "before\nafter", Herb::Printer.print(doc)
      end
    end

    describe "parsed nodes (parse → print identity)" do
      def parse_identity(source, **opts)
        parsed = Herb.parse(source, track_whitespace: true, **opts).value
        Herb::Printer.print(parsed)
      end

      test "identity prints simple HTML" do
        source = "<div>hello</div>"
        assert_equal source, parse_identity(source)
      end

      test "identity prints HTML with attributes" do
        source = '<div class="foo" id="bar">content</div>'
        assert_equal source, parse_identity(source)
      end

      test "identity prints void elements" do
        source = "<br>"
        assert_equal source, parse_identity(source)
      end

      test "identity prints ERB output" do
        source = "<%= @user.name %>"
        assert_equal source, parse_identity(source)
      end

      test "identity prints ERB code" do
        source = "<% if true %>"
        assert_includes parse_identity(source), "<% if true %>"
      end

      test "identity prints HTML comment" do
        source = "<!-- comment -->"
        assert_equal source, parse_identity(source)
      end

      test "identity prints mixed HTML and ERB" do
        source = '<div class="<%= @class %>"><%= @content %></div>'
        assert_equal source, parse_identity(source)
      end

      test "identity prints nested elements" do
        source = "<div><span>text</span></div>"
        assert_equal source, parse_identity(source)
      end

      test "identity prints text content" do
        source = "just text"
        assert_equal source, parse_identity(source)
      end

      test "identity prints ERB if/else/end" do
        source = "<% if @show %>visible<% else %>hidden<% end %>"
        assert_equal source, parse_identity(source)
      end

      # NOTE: ERBBlockNode has a constructor mismatch in this Herb build
      # (generated nodes.rb expects 12 args, C extension provides 9).
      # Skipping until upstream fixes this.
      # test "identity prints ERB block" do
      #   source = "<%= form_with(model: @user) do |f| %><%= f.text_field :name %><% end %>"
      #   assert_equal source, parse_identity(source, analyze: true)
      # end

      test "identity prints doctype" do
        source = "<!DOCTYPE html>"
        assert_equal source, parse_identity(source)
      end
    end
  end
end
