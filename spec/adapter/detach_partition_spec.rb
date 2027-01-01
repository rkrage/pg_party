# frozen_string_literal: true

require "spec_helper"

RSpec.describe PgParty::AdapterDecorator, "#detach_partition" do
  let(:adapter) { double("adapter", postgresql_version: version, open_transactions: transactions) }
  let(:version) { 140000 }
  let(:transactions) { 0 }
  let(:decorator) { described_class.new(adapter) }

  before do
    allow(adapter).to receive(:quote_table_name).with(:parent).and_return('"parent"')
    allow(adapter).to receive(:quote_table_name).with(:child).and_return('"child"')
  end

  it "uses a regular detach by default" do
    expect(adapter).to receive(:execute).with(heredoc_matching('ALTER TABLE "parent" DETACH PARTITION "child"'))
    decorator.detach_partition(:parent, :child)
  end

  it "appends CONCURRENTLY on PostgreSQL 14 and later" do
    expect(adapter).to receive(:execute).with(heredoc_matching('ALTER TABLE "parent" DETACH PARTITION "child" CONCURRENTLY'))
    expect(PgParty.cache).to receive(:clear!)
    decorator.detach_partition(:parent, :child, concurrently: true)
  end

  context "on PostgreSQL 13" do
    let(:version) { 130000 }

    it "rejects concurrent detach before executing SQL" do
      expect(adapter).not_to receive(:execute)
      expect { decorator.detach_partition(:parent, :child, concurrently: true) }
        .to raise_error(NotImplementedError, /Postgres 14/)
    end
  end

  context "inside a transaction" do
    let(:transactions) { 1 }

    it "explains how to run the operation outside of the migration transaction" do
      expect(adapter).not_to receive(:execute)
      expect { decorator.detach_partition(:parent, :child, concurrently: true) }
        .to raise_error(ArgumentError, /disable_ddl_transaction!/)
    end
  end
end
