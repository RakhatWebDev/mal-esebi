/// The words of [text] in lower case. `#` stands for the sign №.
///
/// A question mark is a letter: Excel writes it into a CSV file instead of the
/// Kazakh letters that the encoding of Windows does not have.
List<String> wordsOf(String text) => [
  for (final match in _word.allMatches(
    text.toLowerCase().replaceAll('ё', 'е').replaceAll('№', ' # '),
  ))
    match[0]!,
];

final _word = RegExp(r'[\p{L}\p{N}?#]+', unicode: true);

/// Matches a word from [wordsOf] that begins with one of [beginnings], which
/// have spaces between them. `$` after one means the whole word.
///
/// A Kazakh letter also matches the Russian one that people type instead of it
/// and the question mark. Write it in brackets to match nothing else.
RegExp anyWord(String beginnings) {
  final words = beginnings
      .trim()
      .split(' ')
      .join('|')
      .replaceAllMapped(_kazakh, (match) => _similar[match[0]] ?? match[0]!);
  return RegExp('^(?:$words)');
}

const _similar = {
  'ә': '[әаэ?]',
  'ғ': '[ғг?]',
  'қ': '[қк?]',
  'ң': '[ңн?]',
  'ө': '[өо?]',
  'ұ': '[ұүу?]',
  'ү': '[үұу?]',
  'һ': '[һх?]',
  'і': '[іиi?]',
};
final _kazakh = RegExp('\\[[^\\]]*\\]|[${_similar.keys.join()}]');
