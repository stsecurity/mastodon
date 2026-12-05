# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StatusLengthValidator do
  subject { Fabricate.build :status }

  before { stub_const 'StatusLengthValidator::MAX_CHARS', max_chars }

  let(:max_chars) { 100 }
  let(:over_limit_text) { 'a' * described_class::MAX_CHARS * 2 }

  context 'when status is remote' do
    before { subject.update! account: Fabricate(:account, domain: 'host.example') }

    it { is_expected.to allow_value(over_limit_text).for(:text) }
    it { is_expected.to allow_value(over_limit_text).for(:spoiler_text).against(:text) }
  end

  context 'when status is a local reblog' do
    before { subject.update! reblog: Fabricate(:status) }

    it { is_expected.to allow_value(over_limit_text).for(:text) }
    it { is_expected.to allow_value(over_limit_text).for(:spoiler_text).against(:text) }
  end

  context 'when text is over character limit' do
    it { is_expected.to_not allow_value(over_limit_text).for(:text).with_message(too_long_message) }
  end

  context 'when content warning text is over character limit' do
    it { is_expected.to_not allow_value(over_limit_text).for(:spoiler_text).against(:text).with_message(too_long_message) }
  end

  context 'when text and content warning combine to exceed limit' do
    before { subject.text = 'a' * 50 }

    it { is_expected.to_not allow_value('a' * 55).for(:spoiler_text).against(:text).with_message(too_long_message) }
  end

  context 'when text has space separated linkable URLs' do
    let(:text) { [starting_string, example_link].join(' ') }

    it { is_expected.to allow_value(text).for(:text) }
  end

  context 'when text has non-separated URLs' do
    let(:text) { [starting_string, example_link].join }

    it { is_expected.to_not allow_value(text).for(:text).with_message(too_long_message) }
  end

  context 'with excessively long URLs' do
    let(:text) { "http://example.com/valid?#{'#foo?' * 1000}" }

    it { is_expected.to_not allow_value(text).for(:text).with_message(too_long_message) }
  end

  context 'when remote account usernames cause limit excess' do
    let(:text) { ('a' * 75) + " @alice@#{'b' * 30}.com" }

    it { is_expected.to allow_value(text).for(:text) }
  end

  context 'when remote usernames are attached to long domains' do
    let(:text) { "@alice@#{'b' * Extractor::MAX_DOMAIN_LENGTH * 2}.com" }

    it { is_expected.to_not allow_value(text).for(:text).with_message(too_long_message) }
  end

  context 'with special character strings' do
    let(:multibyte_emoji) { '✨' * described_class::MAX_CHARS }
    let(:zwj_sequence) { '🏳️‍⚧️' * described_class::MAX_CHARS }

    it { is_expected.to allow_values(multibyte_emoji, zwj_sequence).for(:text) }
  end

  context 'with the configured post limits' do
    let(:max_chars) { described_class::MAX_CHARS }

    context 'when the post has no content warning' do
      let(:text) { '🏳️‍⚧️' * 500 }
      let(:text_with_link) { [text_prefix, example_link].join(' ') }
      let(:text_prefix) { 'a' * 476 }
      let(:over_uncut_limit_message) { I18n.t('statuses.over_uncut_character_limit', max: 500) }

      it { is_expected.to allow_values(text, text_with_link).for(:text) }
      it { is_expected.to_not allow_value("#{text}a").for(:text).with_message(over_uncut_limit_message) }
      it { is_expected.to_not allow_value("a#{text_with_link}").for(:text).with_message(over_uncut_limit_message) }

      context 'when the spoiler text is stripped to an empty string' do
        before { subject.spoiler_text = '   ' }

        it { is_expected.to_not allow_value("#{text}a").for(:text).with_message(over_uncut_limit_message) }
      end
    end

    context 'when the post has a content warning' do
      before { subject.spoiler_text = 'CW' }

      let(:text) { 'a' * 2_998 }

      it { is_expected.to allow_value(text).for(:text) }
      it { is_expected.to_not allow_value("#{text}a").for(:text).with_message(too_long_message) }
    end

    context 'when the content warning contains a non-breaking space' do
      before { subject.spoiler_text = "\u00A0" }

      it { is_expected.to allow_value('a' * 501).for(:text) }
    end
  end

  private

  def too_long_message
    I18n.t('statuses.over_character_limit', max: described_class::MAX_CHARS)
  end

  def starting_string
    'a' * 76
  end

  def example_link
    "http://#{'b' * 30}.com/example"
  end
end
