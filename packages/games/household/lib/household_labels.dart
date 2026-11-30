String householdTitle(String locale) => locale.toLowerCase().startsWith('en')
    ? 'Island Household Beta'
    : '島嶼小屋 Beta';

String householdDescription(String locale) =>
    locale.toLowerCase().startsWith('en')
    ? 'Set up a home and see what everyone is doing in real time.'
    : '決定誰住進小屋，看看大家此刻在做什麼。';
