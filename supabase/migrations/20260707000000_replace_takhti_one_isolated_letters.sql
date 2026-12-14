delete from public.qaida_lesson_items
where takhti_number = 1;

insert into public.qaida_lesson_items (
  takhti_number,
  item_order,
  item_type,
  arabic_text,
  transliteration,
  instruction,
  hint_text,
  is_active
)
values
  (1, 1, 'letters', 'ا', 'alif', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 2, 'letters', 'ب', 'baa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 3, 'letters', 'ت', 'taa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 4, 'letters', 'ث', 'thaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 5, 'letters', 'ج', 'jeem', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 6, 'letters', 'ح', 'haa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 7, 'letters', 'خ', 'khaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 8, 'letters', 'د', 'daal', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 9, 'letters', 'ذ', 'dhaal', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 10, 'letters', 'ر', 'raa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 11, 'letters', 'ز', 'zaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 12, 'letters', 'س', 'seen', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 13, 'letters', 'ش', 'sheen', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 14, 'letters', 'ص', 'saad', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 15, 'letters', 'ض', 'daad', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 16, 'letters', 'ط', 'tuaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 17, 'letters', 'ظ', 'zuaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 18, 'letters', 'ع', 'ain', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 19, 'letters', 'غ', 'ghain', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 20, 'letters', 'ف', 'faa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 21, 'letters', 'ق', 'qaaf', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 22, 'letters', 'ك', 'kaaf', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 23, 'letters', 'ل', 'laam', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 24, 'letters', 'م', 'meem', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 25, 'letters', 'ن', 'noon', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 26, 'letters', 'ه', 'haa', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 27, 'letters', 'و', 'waaw', 'Read the isolated letter.', 'Keep the sound short and clear.', true),
  (1, 28, 'letters', 'ي', 'yaa', 'Read the isolated letter.', 'Keep the sound short and clear.', true);
