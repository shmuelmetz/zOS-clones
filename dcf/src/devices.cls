/* devices.cls -- reading a device description, and holding it to
   dcf/device-description.md.

   The specification says what a description must state and what is refused
   (section 2.1, section 4). Nothing read those files but a person, and in one
   evening a person missed two things: a 1403 given a newline character, and a
   1403 that inherited a bs its kind of device refuses. This package is what
   reads them instead.

   The routines are usable as subroutines; devcheck.rex is a wrapper that ends
   with ::requires. A refusal is a line of text, not a condition: a description
   is checked to find everything wrong with it, and raising on the first would
   report one mistake at a time. deviceLoad is for the caller that wants the
   condition, and it raises with every refusal in its text.

   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 29 December 2026. License: MIT, with the repository. */

/* Every field, the classes that take it, and what shape its value has.

   nl says what delimits a line and carriage-control says whether a control
   byte heads one; they are independent, because the output is a file either
   way (Shmuel, 29 December 2026: "an output stream to a printer is still
   going to a file"). An ANSI print file on a byte-stream system is a control
   character in the first column of a line that ends with a line feed. What
   is exclusive is how a line is overprinted: the control byte or the
   backspace, never both. */
::routine deviceFields public
  f = .directory~new
  f['class']            = 'all enum line page none'
  f['like']             = 'all name'
  f['lines-inch']       = 'line,page count'
  f['page-width']       = 'line,page measure'
  f['page-length']      = 'line,page measure'
  f['line-length']      = 'line measure'
  f['bind']             = 'line,page measure'
  f['top']              = 'line,page measure'
  f['bottom']           = 'line,page measure'
  f['left']             = 'line,page measure'
  f['right']            = 'line,page measure'
  f['columns']          = 'page count'
  f['rotation']         = 'page enum 0 90 180 270'
  f['direction']        = 'all enum ltr rtl'
  f['fonts']            = 'page list'
  f['reorder']          = 'all enum yes no'
  f['code-page']        = 'all name'
  f['nl']               = 'line enum cr crlf lf nel nl record'
  f['bs']               = 'line enum destructive nondestructive'
  f['carriage-control'] = 'line enum ansi machine none'
  f['resolution']       = 'page count'
  f['intended']         = 'all text'
  return f

/* What each class must state. The specification says "a description states
   every field its class requires" and does not enumerate them, so this is the
   reading, and it is here where it can be read and argued with rather than
   buried in a check. code-page is not required of a page device while
   devices/README.md's question about it is open, and resolution is wanted only
   where a renderer needs it. */
::routine deviceRequired public
  use strict arg class
  select
    when class == 'line' then
      return 'class lines-inch page-width page-length line-length bind top' -
             'bottom left right direction reorder code-page nl' -
             'carriage-control'
    when class == 'page' then
      return 'class lines-inch page-width page-length bind top bottom left' -
             'right columns rotation direction fonts reorder'
    when class == 'none' then return 'class direction reorder code-page'
    otherwise return 'class'
  end

/* The units a measurement may carry, and the code pages that are EBCDIC. */
::routine deviceUnits public
  return 'i cm mm p c l'

::routine deviceEbcdic public
  return '037 1047'

/* The file holding a description, or '' where the chain has none. */
::routine deviceFile public
  use strict arg name, dirs
  do d over dirs
    p = d || .File~separator || name || '.dev'
    if .File~new(p)~exists then return p
  end
  return ''

/* One file's own lines: what it states, in the order it states them, and what
   could not be read as name = value. */
::routine deviceRead public
  use strict arg path
  r = .directory~new
  r['fields'] = .directory~new
  r['order']  = .array~new
  r['bad']    = .array~new
  shortName = filespec('Name', path)
  n = 0
  /* Opened and closed around the read, not left to arrayIn alone: ooRexx
     keeps one stream object per file, so a description read a second time in
     the same run -- which is every base of more than one description -- comes
     back empty from a stream still sitting at its end. */
  s = .stream~new(path)
  s~open('read')
  lines = s~arrayIn()
  s~close
  do line over lines
    n = n + 1
    parse var line body '#' .
    body = strip(body)
    if body == '' then iterate
    if pos('=', body) = 0 then do
      r['bad']~append(shortName', line' n': "'body'" is not name = value')
      iterate
    end
    parse var body name '=' value
    name = strip(name)~lower
    value = strip(value)
    if r['fields']~hasIndex(name) then
      r['bad']~append(shortName', line' n': 'name 'is stated twice')
    r['fields'][name] = value
    r['order']~append(name)
  end
  return r

/* The chain a description sits in, the description first and its ultimate
   base last, and the fields it ends with. Each field remembers the file it
   came from, which is what --show-device prints (specification, 2.2). */
::routine deviceResolve public
  use strict arg name, dirs
  res = .directory~new
  res['refusals'] = .array~new
  res['fields']   = .directory~new
  res['origin']   = .directory~new
  res['chain']    = .array~new
  seen = .directory~new
  cur = name
  do forever
    if res['chain']~items >= 8 then do
      res['refusals']~append('the like chain from' name 'is deeper than' -
        'eight:' res['chain']~toString('l', ' -> '))
      leave
    end
    if seen~hasIndex(cur) then do
      res['refusals']~append('the like chain from' name 'is a cycle:' -
        res['chain']~toString('l', ' -> ') '->' cur)
      leave
    end
    seen[cur] = 1
    path = deviceFile(cur, dirs)
    if path == '' then do
      if cur == name then
        res['refusals']~append('no description named' cur 'in' -
          dirs~toString('l', ', '))
      else
        res['refusals']~append(cur', named by like, is in no directory' -
          'searched:' dirs~toString('l', ', '))
      leave
    end
    r = deviceRead(path)
    do b over r['bad']
      res['refusals']~append(b)
    end
    res['chain']~append(cur)
    res['read.'cur] = r
    res['path.'cur] = path
    base = r['fields']['like']
    if base == .nil then leave
    cur = base
  end
  /* base first, so that what a description states wins over what it is like */
  do i = res['chain']~items to 1 by -1
    cur = res['chain'][i]
    r = res['read.'cur]
    do fieldName over r['order']
      if fieldName == 'like' then iterate
      res['fields'][fieldName] = r['fields'][fieldName]
      res['origin'][fieldName] = filespec('Name', res['path.'cur])
    end
  end
  return res

/* Every way the description is wrong, as lines of text; an empty array is a
   description this program has nothing against. */
/* asBase: the description is being checked as something another is like, not
   as a device. A base is a partial description on purpose -- base-line states
   no nl, because nl is what decides whether bs or carriage-control belongs,
   and a base that guessed would hand the 1403 a bs the specification refuses.
   So completeness is asked of a description used as a device, which is what
   deviceLoad does, and not of one used as a base. Everything else is asked of
   both: an unknown field or a bad unit in a base is just as wrong. */
::routine deviceCheck public
  use strict arg name, dirs, asBase = 0
  res = deviceResolve(name, dirs)
  bad = res['refusals']
  if bad~items > 0 then return bad
  known = deviceFields()
  fields = res['fields']
  class = fields['class']
  if class == .nil then do
    bad~append(name': no class is stated, and every field is of a class')
    return bad
  end
  nl = fields['nl']
  cc = fields['carriage-control']
  do fieldName over fields~allIndexes
    where = res['origin'][fieldName]
    if \known~hasIndex(fieldName) then do
      bad~append(where': 'fieldName 'is not a field of any device')
      iterate
    end
    parse value known[fieldName] with classes shape values
    value = fields[fieldName]
    if classes \== 'all' then do
      ok = 0
      do c over classes~makeArray(',')
        if c == class then ok = 1
      end
      if ok = 0 then do
        bad~append(where': 'fieldName 'is not a field of a' class 'device')
        iterate
      end
    end
    select
      when shape == 'enum' then
        if wordpos(value, values) = 0 then
          bad~append(where': 'fieldName '=' value 'is not one of:' values)
      when shape == 'count' then
        if \value~dataType('W') then
          bad~append(where': 'fieldName '=' value 'is not a count')
      when shape == 'measure' then do
        unit = deviceMeasureUnit(value)
        if unit == '' then
          bad~append(where': 'fieldName '=' value 'carries no unit; a' -
            'measurement takes one of:' deviceUnits())
        else if unit == 'c' & class \== 'line' then
          bad~append(where': 'fieldName '=' value 'is in character cells,' -
            'which a' class 'device has none of')
      end
      otherwise nop
    end
  end
  /* What the class requires, and how this device overprints. Where a control
     byte heads each line it does the overprinting, and a bs beside it says
     the same thing twice and differently; where there is none, bs is how a
     line is underscored and the device must say which it is. */
  if asBase then required = ''
  else required = deviceRequired(class)
  if class == 'line', required \== '', cc == 'none' then required = required 'bs'
  if class == 'line', cc \== .nil, cc \== 'none', fields['bs'] \== .nil then
    bad~append(res['origin']['bs']': bs =' fields['bs'] 'and carriage-control =' -
      cc 'are two ways to overprint a line, and this device states both')
  do i = 1 to words(required)
    fieldName = word(required, i)
    if fields[fieldName] == .nil then
      bad~append(name'.dev:' fieldName 'is required of a' class 'device and' -
        'is stated nowhere in' res['chain']~toString('l', ' -> '))
  end
  if nl == 'nl' then do
    page = fields['code-page']
    if page \== .nil, wordpos(page, deviceEbcdic()) = 0 then
      bad~append(res['origin']['nl']': nl = nl is the X''15'' newline, and' -
        'code-page =' page 'is not EBCDIC')
  end
  return bad

/* '' where the value carries no unit this program knows. Longest unit first,
   so that cm is not read as the m of nothing. */
::routine deviceMeasureUnit public
  use strict arg value
  do u over 'cm mm i p c l'~makeArray(' ')
    if value~right(u~length) == u then do
      number = value~left(value~length - u~length)
      if number == '' then return ''
      if number~dataType('N') then return u
      if number~left(1) == '.', ('0'number)~dataType('N') then return u
      return ''
    end
  end
  return ''

/* Every field with the file it came from: --show-device, as section 2.2 of
   the specification describes it. */
::routine deviceShow public
  use strict arg name, dirs
  res = deviceResolve(name, dirs)
  out = .array~new
  do r over res['refusals']
    out~append('refused: 'r)
  end
  if res['refusals']~items > 0 then return out
  out~append('device' name', class' res['fields']['class'])
  if res['chain']~items > 1 then
    out~append('  like:' res['chain']~toString('l', ' -> '))
  do fieldName over res['fields']~allIndexes~sort
    out~append('  'fieldName~left(17) res['fields'][fieldName]~left(30) -
      '(from' res['origin'][fieldName]')')
  end
  return out

/* Loading is checking: a description with anything wrong with it is not
   handed to a formatter half read. The condition's text names every refusal,
   one to a line, because a user retyping a file wants all of them at once.
   Raised: a USER condition named DEVICE. */
::routine deviceLoad public
  use strict arg name, dirs
  bad = deviceCheck(name, dirs)
  if bad~items > 0 then
    raise user DEVICE description ('device' name 'is refused:' || '0a'x || -
      bad~toString('l', '0a'x))
  return deviceResolve(name, dirs)['fields']
