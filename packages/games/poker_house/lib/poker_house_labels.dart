bool pokerUsesEnglish(String locale) => locale.toLowerCase().startsWith('en');
String pokerTitle(String locale) =>
    pokerUsesEnglish(locale) ? 'Island Poker House' : '島嶼撲克屋';
String pokerDescription(String locale) => pokerUsesEnglish(locale)
    ? 'Draw and discard to collect a crew or a triple.'
    : '摸一張、打一張，搶先湊齊團體或三條。';
