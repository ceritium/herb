# frozen_string_literal: true

module Herb
  class Printer < Visitor
    attr_reader :output #: String

    def initialize
      super
      @output = String.new
    end

    # Convenience class method.
    #: (Herb::AST::Node) -> String
    def self.print(node)
      printer = new
      printer.visit(node)
      printer.output
    end

    # -- Document --

    def visit_document_node(node)
      visit_all(node.children)
    end

    # -- HTML Elements --

    def visit_html_element_node(node)
      visit(node.open_tag)
      visit_all(node.body) if node.body
      visit(node.close_tag)
    end

    def visit_html_open_tag_node(node)
      write(node.tag_opening&.value)
      write(node.tag_name&.value)
      visit_all(node.children) if node.children
      write(node.tag_closing&.value)
    end

    def visit_html_conditional_open_tag_node(node)
      visit(node.conditional)
    end

    def visit_html_close_tag_node(node)
      write(node.tag_opening&.value)
      write(node.tag_name&.value)
      visit_all(node.children) if node.children
      write(node.tag_closing&.value)
    end

    def visit_html_omitted_close_tag_node(_node)
      # Omitted close tags produce no output
    end

    def visit_html_virtual_close_tag_node(_node)
      # Virtual close tags produce no output
    end

    def visit_html_conditional_element_node(node)
      visit(node.open_conditional)
      visit_all(node.body) if node.body
      visit(node.close_conditional)
    end

    # -- HTML Attributes --

    def visit_html_attribute_node(node)
      visit(node.name)
      write(node.equals&.value)
      visit(node.value)
    end

    def visit_html_attribute_name_node(node)
      visit_all(node.children) if node.children
    end

    def visit_html_attribute_value_node(node)
      write(node.open_quote&.value) if node.quoted
      visit_all(node.children) if node.children
      write(node.close_quote&.value) if node.quoted
    end

    # -- Text & Literals --

    def visit_html_text_node(node)
      write(node.content)
    end

    def visit_literal_node(node)
      write(node.content)
    end

    def visit_ruby_literal_node(node)
      write(node.content)
    end

    def visit_ruby_html_attributes_splat_node(node)
      write(node.content)
    end

    def visit_whitespace_node(node)
      write(node.value&.value)
    end

    # -- HTML Comments, Doctype, XML, CDATA --

    def visit_html_comment_node(node)
      write(node.comment_start&.value)
      visit_all(node.children) if node.children
      write(node.comment_end&.value)
    end

    def visit_html_doctype_node(node)
      write(node.tag_opening&.value)
      visit_all(node.children) if node.children
      write(node.tag_closing&.value)
    end

    def visit_xml_declaration_node(node)
      write(node.tag_opening&.value)
      visit_all(node.children) if node.children
      write(node.tag_closing&.value)
    end

    def visit_cdata_node(node)
      write(node.tag_opening&.value)
      visit_all(node.children) if node.children
      write(node.tag_closing&.value)
    end

    # -- ERB Content --

    def visit_erb_content_node(node)
      print_erb_tag(node)
    end

    def visit_erb_end_node(node)
      print_erb_tag(node)
    end

    def visit_erb_else_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
    end

    def visit_erb_yield_node(node)
      print_erb_tag(node)
    end

    # -- ERB Open Tag --

    def visit_erb_open_tag_node(node)
      write(node.tag_opening&.value)
      write(node.content&.value)
      write(node.tag_closing&.value)
      write(node.tag_name&.value)
      visit_all(node.children) if node.children
    end

    # -- ERB Control Flow --

    def visit_erb_if_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.subsequent)
      visit(node.end_node)
    end

    def visit_erb_unless_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.else_clause)
      visit(node.end_node)
    end

    def visit_erb_block_node(node)
      print_erb_tag(node)
      visit_all(node.body) if node.body
      visit(node.rescue_clause)
      visit(node.else_clause)
      visit(node.ensure_clause)
      visit(node.end_node)
    end

    def visit_erb_case_node(node)
      print_erb_tag(node)
      visit_all(node.children) if node.children
      visit_all(node.conditions) if node.conditions
      visit(node.else_clause)
      visit(node.end_node)
    end

    def visit_erb_case_match_node(node)
      print_erb_tag(node)
      visit_all(node.children) if node.children
      visit_all(node.conditions) if node.conditions
      visit(node.else_clause)
      visit(node.end_node)
    end

    def visit_erb_when_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
    end

    def visit_erb_in_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
    end

    def visit_erb_while_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.end_node)
    end

    def visit_erb_until_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.end_node)
    end

    def visit_erb_for_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.end_node)
    end

    def visit_erb_begin_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.rescue_clause)
      visit(node.else_clause)
      visit(node.ensure_clause)
      visit(node.end_node)
    end

    def visit_erb_rescue_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
      visit(node.subsequent)
    end

    def visit_erb_ensure_node(node)
      print_erb_tag(node)
      visit_all(node.statements) if node.statements
    end

    # -- ERB Render & Strict Locals (metadata nodes, print ERB tags) --

    def visit_erb_render_node(node)
      print_erb_tag(node)
    end

    def visit_erb_strict_locals_node(node)
      print_erb_tag(node)
    end

    # -- Ruby metadata nodes (no output) --

    def visit_ruby_render_local_node(_node)
      # Metadata node, no direct output
    end

    def visit_ruby_strict_local_node(_node)
      # Metadata node, no direct output
    end

    private

    #: (String?) -> void
    def write(text)
      @output << text if text
    end

    # Print the opening ERB tag portion (tag_opening + content + tag_closing).
    # Shared by all ERB node types that have these three fields.
    def print_erb_tag(node)
      write(node.tag_opening&.value)
      write(node.content&.value)
      write(node.tag_closing&.value)
    end
  end
end
