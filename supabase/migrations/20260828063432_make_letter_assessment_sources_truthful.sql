alter table public.pronunciation_letter_results
add column if not exists detail_source text;

alter table public.pronunciation_letter_results
alter column letter_score drop default,
alter column letter_score drop not null;

update public.pronunciation_letter_results
set detail_source = 'rule_mapped_legacy'
where detail_source is null;

alter table public.pronunciation_letter_results
alter column detail_source set default 'rule_mapped',
alter column detail_source set not null;

alter table public.pronunciation_letter_results
drop constraint if exists pronunciation_letter_results_detail_source_check;

alter table public.pronunciation_letter_results
add constraint pronunciation_letter_results_detail_source_check
check (detail_source in ('azure_detail', 'rule_mapped', 'rule_mapped_legacy'));

comment on column public.pronunciation_letter_results.detail_source is
  'Origin of the letter detail. Numeric scores are shown only for traceable azure_detail rows.';

comment on column public.pronunciation_letter_results.letter_score is
  'Nullable provider-sourced score. Rule-mapped Makharij suggestions must leave this null.';
