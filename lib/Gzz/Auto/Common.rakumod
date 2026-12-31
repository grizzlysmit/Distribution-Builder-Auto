use v6.d;
#use v6.*;
unit module Gzz::Auto::Common:ver<0.0.1>:auth<Francis Grizzly Smit (grizzly@smit.id.au)>;
#use experimental :rakuast;
#use MONKEY;
use JSON::Fast;
use Grammar::Tracer;

constant $home is export = $*HOME;
#`«««############################################################
#                                                               #
#                                                               #
#                                                               #
#      Auxilery functions for the grammars and other stuff      #
#                                                               #
#                                                               #
#                                                               #
##############################################################»»»

sub digits(Str:D $Base, :&die-callback:(*@msg) = &die --> Regex) is export {
    my UInt:D $base = $Base.UInt;
    given $base {
        when 2..10 {
            my Str:D $bound = chr(ord('0') + $base - 1);
            my Str:D $pattern = "<[0..{$base}]>";
            return rx/ <$pattern>+ /;
        }
        when 11 { return rx/ [ <[0..9]> || 'a' || 'A' ]+ /; }
        when 12..36 {
            my Str:D $upper = chr(ord('A') + $base - 1);
            my Str:D $lower = chr(ord('a') + $base - 1);
            my Str:D $pattern = "<[0..9] + [a..{$lower}] + [A..{$upper}]>";
            return rx/ <$pattern>+ /;
        }
        default {
            &die-callback("Error: base out of range valid values are 2..36 you gave me base == {$base}");
        }
    }
}

sub resolve-dir(Str:D $dir, Bool $relitive-to-home = True,
                IO::Handle:D $handle = '/dev/null'.IO.open( :append, :mode<rw>, :out-buffer(False)) --> Str) is export {
    my Str $Dir = ~$dir;
    #$handle.say: $Dir;
    $Dir = $home if $Dir eq '~';
    $Dir = $home if $Dir ~~ rx/ ^ '{' \s* '$*HOME' \s* '}' $ /;
    $Dir = $home if $Dir ~~ rx/ ^ '{' \s* '$HOME' \s* '}' $ /;
    $Dir ~~ s:g/ '{' \s* '$HOME' \s* '}' /$home/;
    $Dir ~~ s:g/ '{' \s* '$*HOME' \s* '}' /$home/;
    $Dir = $home if $Dir ~~ rx/ ^ '$*HOME' $ /;
    $Dir = $home if $Dir ~~ rx/ ^ '$HOME' $ /;
    $Dir ~~ s! ^ '~' \/ !$home\/!;
    $Dir ~~ s! ^^ '$HOME' \/ !$home\/!;
    $Dir ~~ s! ^^ '$*HOME' \/ !$home\/!;
    if $Dir ~~ rx! ^^ $<start> = [ '~' <-[ \/ ]> +  ] \/ ! {
        my Str $start = ~$<start> // Str;
        given $start {
            when '~root' { $Dir ~~ s! ^^ '~' !\/!; }
            default {
                my Str @candidates = dir('/home', test => { "/home/$_".IO.d && $_ ne '.' && $_ ne '..' }).map: { $_.Str };
                my Str $start_d = $start.substr(1);
                my Str @cands = @candidates.grep: { rx/ \/ $start_d $$ / };
                if @cands == 1 {
                    my Str $candidate = @cands[0];
                    $Dir ~~ s! ^^ $start \/ !$candidate\/!;
                } else {
                    $handle.say: "cannot resolve $start";
                    return $dir;
                }
            }
        }
    }
    $Dir = "$home/$Dir" if $relitive-to-home && $Dir !~~ rx! ^^ \/ !;
    #$handle.say: $Dir;
    return $Dir // Str;
} # sub resolve-dir(Str:D $dir, Bool $relitive-to-home = True --> Str)  #

sub close-quote(Str:D $quote --> Str:D) is export {
    my Str:D $result = $quote;
    my $BEGIN = '{';
    my $END   = '}';
    given $quote {
        when '['    { $result = ']';    }
        when '«'    { $result = '»';    }
        when '('    { $result = ')';    }
        when $BEGIN { $result = $END;   }
        when '['    { $result = ']';    }
        when '<'    { $result = '>';    }
        default     { $result = $quote; }
    }
    #set-opening-quote($quote);
    #set-closing-quote($result);
    return $result;
}

sub mk-regex(Str:D $close-quote --> Regex) is export {
    my Str:D $pattern = qq[ '{$close-quote}' ];
    given $close-quote {
        when "'" { $pattern = qq[ "{$close-quote}" ]; }
        when '"' { $pattern = qq[ '{$close-quote}' ]; }
        when ']' { $pattern = qq[ '{$close-quote}' ]; }
        when ')' { $pattern = qq[ '{$close-quote}' ]; }
    }
    return rx/ <$pattern> /;
}

sub mkbody-regex(Str:D $quote --> Regex) is export {
    my Str:D $pattern = qq« [ <-[$quote]>+ [ [ [ '\\\\' ]* \\ <[$quote]> ]+ <-[$quote]>+ ]* ]? »;
    given $quote {
        when "'" { $pattern = qq« [ <-[\\$quote]>+ [ [ [ '\\\\' ]* \\ <[\\$quote]> ]+ <-[\\$quote]>+ ]* ]? »; }
        when '"' { $pattern = qq« [ <-[\\$quote]>+ [ [ [ '\\\\' ]* \\ <[\\$quote]> ]+ <-[\\$quote]>+ ]* ]? »; }
        when ']' { $pattern = qq« [ <-[\\$quote]>+ [ [ [ '\\\\' ]* \\ <[\\$quote]> ]+ <-[\\$quote]>+ ]* ]? »; }
        when ')' { $pattern = qq« [ <-[\\$quote]>+ [ [ [ '\\\\' ]* \\ <[\\$quote]> ]+ <-[\\$quote]>+ ]* ]? »; }
    }
    return rx/ <$pattern> /;
}


multi infix:<cmp>(%a where { %a<value> ~~ Allomorph:D}, %b where { %b ~~ Allomorph:D} --> Order:D) is export {
    return %a<value> cmp %b<value>;
}



multi infix:<eqv>(%a where { %a<value> ~~ Allomorph:D}, %b where { %b ~~ Allomorph:D} --> Bool:D) is export {
    return %a<value> eqv %b<value>;
}


multi infix:<===>(%a where { %a<value> ~~ IntStr:D }, %b where { %b<value> ~~ IntStr:D } --> Bool:D) is export {
    return %a<value> === %b<value>;
}


sub isString($expr --> Bool:D) is export {
    given $expr {
        when Str       { return True;  }
        when Allomorph { return True;  }
        default        { return False; }
    }
}

sub unwrap(Str:D $expr is copy --> Str:D) is export {
    $expr ~~ s/ ^ '{' \s* ( .* ) \s* '}' $ /$0/;
    return $expr;
}

enum ErrorAction is export <ignoreError leaveVar throwExcept>;

enum VarType is export <unknown-var variable value-type system-var frame-var const-var function parameter literal class-def class-not-found unknown-modifier array-var hash-var>;

enum Definedness-t is export <Undefined Defined Either>;

enum Perms         is export ( pmNull => 0, pmRead => 1, pmWrite => 2, pmRW => 3, pmX => 4, pmRX => 5, pmWX => 6, pmRWX => 7 );

sub str2Perms(Str:D $perms_ --> Perms:D) {
    my Perms:D $perms = pmRead;
    given $perms_.lc {
        when ''                    { $perms = pmNull;  }
        when 'r'|'pmread'|'read'   { $perms = pmRead;  }
        when 'w'|'pmwrite'|'write' { $perms = pmWrite; }
        when 'rw'|'pmrw'           { $perms = pmRW;    }
        when 'x'|'pmx'             { $perms = pmX;     }
        when 'rx'|'pmrx'           { $perms = pmRX;    }
        when 'wx'|'pmwx'           { $perms = pmWX;    }
        when 'rwx'|'pmrwx'         { $perms = pmRWX;   }
        default                    { $perms = pmRead;  }
    }
    return $perms;
}

sub str2varType(Str:D $var_ --> VarType:D) {
    my VarType:D $var = unknown-var;
    given $var_ {
        when rx:i/ ^ 'variable' $ /                { $var = variable;         }
        when rx:i/ ^ 'value-type' $ /              { $var = value-type;       }
        when rx:i/ ^ 'system-var' $ /              { $var = system-var;       }
        when rx:i/ ^ 'frame-var' $ /               { $var = frame-var;        }
        when rx:i/ ^ 'const-var' $ /               { $var = const-var;        }
        when rx:i/ ^ 'function' $ /                { $var = function;         }
        when rx:i/ ^ 'parameter' $ /               { $var = parameter;        }
        when rx:i/ ^ 'literal' $ /                 { $var = literal;          }
        when rx:i/ ^ 'class-def' $ /               { $var = class-def;        }
        when rx:i/ ^ 'class-not-found' $ /         { $var = class-not-found;  }
        when rx:i/ ^ 'unknown-modifier' $ /        { $var = unknown-modifier; }
        when rx:i/ ^ 'unknown' [ '-' \w+ ]* $ /    { $var = unknown-var;      }
        default                                    { $var = class-not-found;  }
    }
    return $var;
}

#`«««######################
#                         #
#   some useful regexes   #
#                         #
########################»»»
constant $type-pattern      is export = rx/ \w+ [ [ '-' || '::' ] \w+ ]* [ ':D' || ':U' ]? /;
constant $id-pattern        is export = rx/ \w+ [ [ '-' || '::' ] \w+ ]* /;
constant $qualify-access    is export = rx/ [ [ [ '.' || ':' ] \w+ [ [ '-' ]? \w+ ]* ]* || '[' \s* \d \s* ']' ]* /;
constant $path-pattern      is export = rx/ [ \/? <-[\/]>+ [ \/ <-[\/]>+ ]* \/? ] /;
constant $sigil             is export = rx/ [ '$' || '@' || '%' || '&' || '&&' ] /;  
constant $param-sigil       is export = rx/ [ '$' || '@' || '%' || '&' || '*@' || '*%' || '\\' || '|' ] /;  # leave the last two unimplemented for now #
constant $twigil            is export = rx/ [ '*' || '?' ] /; # that will do for now #
constant $variable          is export = rx/ $sigil [ $twigil ]? $id-pattern /;
constant $scalar-variable   is export = rx/ '$' [ $twigil ]? $id-pattern /;
constant $hash-variable     is export = rx/ '%' [ $twigil ]? $id-pattern /;
constant $array-variable    is export = rx/ '@' [ $twigil ]? $id-pattern /;
constant $function-variable is export = rx/ [ '&' [ $twigil ]? ]? $id-pattern /;
constant $parameter         is export = rx/ [ [ [ $sigil [ $twigil ]? ]? $id-pattern ] ||
                                               [ [ 'self.']? $id-pattern [ '(' [ \s* [ [ $sigil [ $twigil ]? ]? $id-pattern ] [ \s* ','
                                               \s* [ [ $sigil [ $twigil ]? ]? $id-pattern ] ]* ]? ')' ] ] ] /;
constant $parameters        is export = rx/ [ \s* $parameter [ \s* ',' \s* $parameter ]* ]? \s* /;
constant $params            is export = rx/ [ '(' $parameters ')' || ':' $parameters  <?before ';'> ] /;
constant $real-pattern      is export = rx/ [ [ \d* '.' \d+ [ [ 'e' || 'E' ] [ '-' || '+' ]? \d+ ]? ] || [ \d+ [ '.' \d+ [ [ 'e' || 'E' ] [ '-' || '+' ]? \d+ ]? ]? ] ] /;
constant $numeric-pattern   is export = rx/ [ [ [ '-' || '+' ]? $real-pattern ] || [ [ '-' || '+' ]? $real-pattern [ '-' || '+' ] $real-pattern 'i' ] ||
                                                                                                                        [ [ '-' || '+' ]? $real-pattern  'i' ] ] /;

subset Identifier is export of Str where * ~~ rx/ ^ $id-pattern $ /;

subset Variable is export of Str where * ~~ rx/ ^ $variable $ /;

subset TypeSpec is export of Str where * ~~ rx/ ^ $type-pattern $ /;

subset Definedness is export of Str where * ~~ rx/ ^ [ 'D' || 'U' ]? $ /;

subset TypeSpecDefinedness is export of Array where * ~~ [Identifier, Bool:D, Definedness:D];

subset Multitype is export of Any where * !~~ Hash | Array;

sub Definedness2Definedness-t(Definedness:D $def) is export {
    return (($def eq '') ?? Either !! (($def eq 'U') ?? Undefined !! Defined));
}

sub Definedness-t2Definedness(Definedness-t:D $def --> Definedness:D) is export {
    given $def {
        when Undefined { return 'U'; }
        when Defined   { return 'D'; }
        when Either    { return '';  }
    }
}

sub isInt(Str:D $val --> Bool:D) is export {
    CATCH {
        when X::Str::Numeric { return .Bool; }
        when X::AdHoc        { return .Bool; }
        default {
            #$handle.say: "{.^name}: {.Str}";
            #.rethrow;
            return .Bool;
        }
    }
    my $tmp  = $val.Int;
    return True;
}

sub isNumeric(Str:D $val --> Bool:D) is export {
    CATCH {
        when X::Str::Numeric { return .Bool; }
        when X::AdHoc        { return .Bool; }
        default {
            #$handle.say: "{.^name}: {.Str}";
            #.rethrow;
            return .Bool;
        }
    }
    my $tmp  = $val.Numeric.Bool;
    return $tmp;
}

sub coercible-to-numeric($arg --> Bool:D) is export {
    given $arg {
        when Numeric { return True; }
        when Str     {
            if $arg ~~ rx/ ^ '<' $<num> = [ .* ] '>' $ / {
                return isNumeric(~$<num>).Bool;
            } elsif isNumeric($arg).so {
                return True;
            }
        }
        default { return False; }
    }
}

sub coerce-to-numeric($arg --> Bool:D) is export {
    given $arg {
        when Numeric { return $arg.Numeric; }
        when Str {
            if $arg ~~ rx/ ^ '<' $<num> = [ .* ] '>' $ / {
                return ~$<num>.Numeric; #`« will throw an exception if $<num> is not Numeric »
            } elsif isNumeric($arg).so {
                return $arg.Numeric;
            }
        }
        default { return $arg.Numeric; #`« probably thows an exception as probably not numeric » }
    }
}

sub coerce-to-int($arg --> Int:D) is export {
    my Numeric $n = coerce-to-numeric($arg); #`« Coerce to Numeric or throw an Exception »
    given  $n {
        when Int     { return $n.Int;     }
        when Complex { return $n.re.round }
        when Real    { return $n.round;   }
        default      { return $n.Int; #`« what the heck gets here? Numerics are either Complex or Real surely, and IntStr, et al are Numeric »}
    }
}

sub infix:<defEqv>(TypeSpecDefinedness:D $a, TypeSpecDefinedness:D $b --> Bool:D) is export {
    my Identifier:D    $lhs-type = $a[0];
    my Identifier:D    $rhs-type = $b[0];
    my Bool:D          $lhs-null = $a[1];
    my Bool:D          $rhs-null = $b[1];
    my Definedness-t:D $lhs-def  = Definedness2Definedness-t($a[2]);
    my Definedness-t:D $rhs-def  = Definedness2Definedness-t($b[2]);
    given $lhs-def {
        when Undefined {
            given $rhs-def {
                when Undefined { return True; }
                when Defined   { return False; }
                when Either    {
                    if $rhs-null {
                        return True;
                    } else {
                        return False;
                    }
                }
            }
        }
        when Defined   {
            given $rhs-def {
                when Undefined { return False; }
                when Defined   { return True; }
                when Either    {
                    if $rhs-null {
                        return False;
                    } else {
                        return True;
                    }
                }
            }
        }
        when Either    {
            given $rhs-def {
                when Undefined { return True; }
                when Defined   { return True; }
                when Either    { return True; }
            }
        }
    }
}

class Frame       {...}
class SymbolTable {...}
class CommonObj   {...}
role  GrammarBase {...}
role  Script      {...}
role  Klass       {...}
class Unknown     {...}

my IO::Handle:D  $handle-global       = '/dev/tty'.IO.open( :append, :mode<rw>, :out-buffer(False));
my Bool:D        $debug-global        = True;

role CommonBase is export {
    has              %.meta          is rw;
    has Str:D        $.log           is rw  = '/dev/tty';
    has IO::Handle:D $.handle        is rw  = $handle-global; 
    has Bool:D       $.debug         is rw  = $debug-global;
    has UInt:D       $.parse-max     is rw  = 0;

    method start(::?CLASS:D:   --> Bool) { ... }
    method get-meta(::?CLASS:D:  --> Hash ) is rw {
        return %!meta;
    }
    method get-log(::?CLASS:D:  --> Str:D ) is rw {
        return $!log;
    }
    method get-handle(::?CLASS:D:   --> IO::Handle:D) is rw {
        return $!handle;
    }
    method get-debug(::?CLASS:D:  --> Bool:D ) is rw {
        return $!debug;
    }
    method get-parse-max(::?CLASS:D:  --> UInt:D ) is rw {
        return $!parse-max;
    }
    method params-str(::?CLASS:D:  --> Str:D) {
        return qq<:log({$!log.Str}), :handle({$!handle.Str}), :debug({$!debug.Str}), :parse-max({$!parse-max.Str})>;
    }
    method Str(::?CLASS:D:  --> Str:D) {
        return qq<({%!meta.Str}, {self.params-str})>;
    }
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<:log({$!log.raku}), :handle({$!handle.raku}), :debug({$!debug.raku}), :parse-max({$!parse-max.raku})>;
    }
    method raku(::?CLASS:D:  --> Str:D) {
        return qq<CommonBase.new({%!meta.raku}, {self.params-raku})>;
    }
    method params-gist(::?CLASS:D:  --> Str:D) {
        return qq<:log({$!log.gist}), :handle({$!handle.gist}), :debug({$!debug.gist}), :parse-max({$!parse-max.gist})>;
    }
    method gist(::?CLASS:D:  --> Str:D) {
        return qq<({%!meta.gist}, {self.params-gist})>;
    }
    method convert-hash-to-internal-format(::?CLASS:D: %hash, Str $frame-name --> Frame:D) { ... }
    method convert-array-to-internal-format(::?CLASS:D: @array --> Array) { ... }
    method convert-to-internal-format(::?CLASS:D: %actions --> Frame:D) { ... }
    method resolve(::?CLASS:D: Str:D $result --> Str:D) { ... }
    method eval-expr(::?CLASS:D: Str:D $expr) { ... }

    method recurse-type-name(::?CLASS:D: Str:D $name, Int:D $count = 0 --> Hash) {
        my %result;
        my $OPEN   = rx/ '[' /;
        my $CLOSED = rx/ ']' /;
        given $name {
            when rx/ ^ $<start> = [ 'Array' || 'Hash' ] $OPEN $<rest> = [ .* ] $ / {
                $count++;
                %result = type => ~$<start>, count => $count, tail => self.recurse-type-name(~$<rest>, $count);
            }
            when rx/ ^ [ $<type> = [ \w+ [ [ '-' || '::' ] \w+ ]*  ] [ ':' $<def> = [ 'D' || 'U' ] ]? ] $CLOSED [ $<rest> = [ [ $CLOSED ]+ ] ]? $ / {
                $count--;
                my Str $tail = self.recurse-type-name(~$<rest>, $count) if $<rest>;
                my Str $def = ~$<def> if $<def>;
                %result = type => ~$<type>, def => $def, count => $count, tail => $tail;
            }
            when rx/ ^ $CLOSED [ $<rest> = [ [ $CLOSED ]+ ] ]? $ / {
                $count--;
                my Str $tail = self.recurse-type-name(~$<rest>, $count) if $<rest>;
                %result = count => $count, tail => $tail;
            }
            when rx/ ^ $<start> = [ 'Array' || 'Hash' ]  $ / {
                %result = type => ~$<start>, count => $count, tail => Str;
            }
            when rx/ ^ [ $<type> = [ \w+ [ [ '-' || '::' ] \w+ ]*  ] [ ':' $<def> = [ 'D' || 'U' ] ]? ] $ / {
                my Str $def = ~$<def> if $<def>;
                %result = type => ~$<start>, def => $def, count => $count, tail => '';
            }
            default {
                self.die-handle(qq<Error: count didn't terminate at 0 found {$count}>) if $count != 0;
            }
        }
        return %result;
    } # method recurse-type-name(Str:D $name, Int:D $count = 0 --> Hash) #

    method mkTypeSpecDefinedness(::?CLASS:D: %spec, Bool:D $null --> TypeSpecDefinedness) {
        my Bool:D        $debug  = self.get-debug();
        my Str:D         $type   = '';
        my Definedness:D $def    = '';
        my Int:D         $count  = 0;
        my Str:D         $OPEN   = '[';
        my Str:D         $CLOSED = ']';
        my %arg1 = name => '%spec', value => %spec, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        self.dd-handle(|@args) if $debug;
        my %current = %spec;
        while %current && (%current<tail>:exists) {
            if %current<type>:exists {
                $type   ~= %current<type>;
                $type   ~= $OPEN if %current<tail>;
                $def     = %current<def> if %current<def>:exists;
                $count   = %current<count> if %current<count>:exists;
                last       unless %current<tail>:exists;
                %current = %current<tail>;
            } elsif %current<tail>:exists {
                $type   ~= $CLOSED if %current<tail>;
                $def     = %current<def> if %current<def>:exists;
                $count   = %current<count> if %current<count>:exists;
                last       unless %current<tail>:exists;
                %current = %current<tail>;
            }
        }
        self.die-handle(qq<Error: square bracket count wrong! \$count == {$count}!!!>) unless $count == 0;
        return $type, $null, $def;
    } # method mkTypeSpecDefinedness(%spec, Bool:D $null --> TypeSpecDefinedness) #

    method get-type-name(::?CLASS:D: ::T $value --> TypeSpecDefinedness) {
        my Bool:D $debug       = self.get-debug;

        my Str:D         $type = T.^name;
        my Bool:D        $null = True;
        my Definedness:D $def  = '';

        with $value {
            $null = False;
            $def  = 'D';
        } else {
            $def  = 'U';
        }
        my @result  = $type, $null, $def;
        given $value {
            when Str                    { @result = $type, $null, $def; }
            when Int                    { @result = $type, $null, $def; }
            when Rat                    { @result = $type, $null, $def; }
            when FatRat                 { @result = $type, $null, $def; }
            when Num                    { @result = $type, $null, $def; }
            when Complex                { @result = $type, $null, $def; }
            when IntStr                 { @result = $type, $null, $def; }
            when RatStr                 { @result = $type, $null, $def; }
            when NumStr                 { @result = $type, $null, $def; }
            when ComplexStr             { @result = $type, $null, $def; }
            when Instant                { @result = $type, $null, $def; }
            when IO::Path               { @result = $type, $null, $def; }
            when Kernel                 { @result = $type, $null, $def; }
            when Distro                 { @result = $type, $null, $def; }
            when VM                     { @result = $type, $null, $def; }
            when Raku                   { @result = $type, $null, $def; }
            when IO::Spec               { @result = $type, $null, $def; }
            when Date                   { @result = $type, $null, $def; }
            when DateTime               { @result = $type, $null, $def; }
            when Duration               { @result = $type, $null, $def; }
            when Instant                { @result = $type, $null, $def; }
            when Collation              { @result = $type, $null, $def; }
            when Regex                  { @result = $type, $null, $def; }
            when Distribution::Path     { @result = $type, $null, $def; }
            when Distribution::Resource { @result = $type, $null, $def; }
            when Encoding::Registry     { @result = $type, $null, $def; }
            when Whatever               { @result = $type, $null, $def; }
            when Thread                 { @result = $type, $null, $def; }
            when ThreadPoolScheduler    { @result = $type, $null, $def; }
            when Array | Hash {
                my %result = self.recurse-type-name($type);
                @result = self.mkTypeSpecDefinedness(%result, $null);
            } # when Array | Hash #
            default {
                @result = $type, $null, $def;
            }
        } # given $value #
        return @result;
    } # method get-type-name($value --> TypeSpecDefinedness) #

    method symbol-table-add(::?CLASS:D: %frame where { %frame ~~ Hash } --> Bool:D) { ... }
    method pop-symbol-table(::?CLASS:D:   ) { ... }
    method resolve-symbol(::?CLASS:D: Variable:D $name --> Klass[Any])  { ... }
    method ls-l(::?CLASS:D: Bool:D :$tree = False, *@args --> Bool:D) { ... }
    method die-handle(Str:D $msg, IO::Handle:D :$handle = self.get-handle --> Bool) { ... }
    method my-variable(::?CLASS:D: Variable:D $name,
                            ::T $value, Str:D :$type-name is copy = T.^name,
                            VarType:D :$var is copy = variable,
                            Str:D :$perms = 'rw', Bool:D :$raku-class is copy = True --> Bool:D) { ... }
    method parse-string(::?CLASS:D: Str:D $str-lit is copy, UInt :$count is copy = 0, Str:D :$opening-quote = '"',
                                                                       Str:D :$closing-quote = '"',
                                                                       Bool :$interpretable = True,
                                                                       ErrorAction:D :$action = ignoreError --> Str:D)  { ... }
} # role CommonBase #

class CommonIntermediate does CommonBase is export {
    method new(::?CLASS:U:    :%meta,
                Str:D         :$log           = '/dev/tty',
                IO::Handle:D  :$handle        = '/dev/null'.IO.open( :append, :mode<rw>, :out-buffer(False)),
                Bool:D        :$debug         = False,
                UInt:D        :$parse-max     = 30,
                GrammarBase   :$grammar-base  = GrammarBase  --> CommonIntermediate:D) {
        my $obj   = self.bless(:%meta, :$log, :$handle, :$debug, :$parse-max, :$grammar-base);
        return $obj;
    }
    method start(::?CLASS:D:   --> Bool) {
        return False;
    }
    #`«««
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<:log({$!log.raku}), :handle({$!handle.raku}), :debug({$!debug.raku}), :parse-max({$!parse-max.raku})>;
    }
    #»»»
    method Str(::?CLASS:D:  --> Str:D) {
        with self {
            return qq<({%!meta.Str}, {self.params-str})>;
        } else {
            return qq<CommonIntermediate>;
        }
    }
    #`«««
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<:log({$!log.raku}), :handle({$!handle.raku}), :debug({$!debug.raku}), :parse-max({$!parse-max.raku})>;
    }
    #»»»
    method raku(::?CLASS:D:  --> Str:D) {
        with self {
            return qq<CommonIntermediate.new({%!meta.raku}, {self.params-raku})>;
        } else {
            return qq<CommonIntermediate>;
        }
    }
    method gist( --> Str:D) {
        with self {
            return qq<({%!meta.gist}, {self.params-gist})>;
        } else {
            return qq<CommonIntermediate>;
        }
    }
    method convert-hash-to-internal-format(::?CLASS:D: %hash, Str $frame-name --> Frame:D) {
        return Frame.new(:$frame-name);
    }
    method convert-array-to-internal-format(::?CLASS:D: @array --> Array) {
        return Array.new;
    }
    method convert-to-internal-format(::?CLASS:D: %actions --> Frame:D) {
        return Frame.new(:frame-name('&&Dummy'));
    }
    method resolve(::?CLASS:D: Str:D $result --> Str:D) {
        return '';
    }
    method eval-expr(::?CLASS:D: Str:D $expr) {
        return $expr;
    }

    method symbol-table-add(::?CLASS:D: %frame where { %frame ~~ Frame } --> Bool:D) {
        return False;
    }
    method pop-symbol-table(::?CLASS:D:   --> Frame:D ) {
        return Frame.new;
    }
    method resolve-symbol(::?CLASS:D: Variable:D $name --> Klass[Any])  {
        return mkKlass(Unknown);
    }
    method ls-l(::?CLASS:D: Bool:D :$tree = False, *@args --> Bool:D) {
        return False;
    }
    method die-handle(Str:D $msg, IO::Handle:D :$handle = self.get-handle --> Bool) {
        return False;
    }
    method my-variable(::?CLASS:D: Variable:D $name,
                            ::T $value, Str:D :$type-name is copy = T.^name,
                            VarType:D :$var is copy = variable,
                            Str:D :$perms = 'rw', Bool:D :$raku-class is copy = True --> Bool:D) {
        return False;
    }
    method parse-string(::?CLASS:D: Str:D $str-lit is copy, UInt :$count is copy = 0, Str:D :$opening-quote = '"',
                                                                       Str:D :$closing-quote = '"',
                                                                       Bool :$interpretable = True,
                                                                       ErrorAction:D :$action = ignoreError --> Str:D)  {
        return '';
    }

} # class CommonIntermediate does CommonBase is export #

#`«««#################################################################################################
#                                                                                                    #
#                                                                                                    #
#      Only call this from the main module (i.e. Distribution::Builder::Auto), as it will form       #
#      a closure, and we only need one of them as they are effectively an object instance.           #
#                                                                                                    #
#                                                                                                    #
#                                                                                                    #
###################################################################################################»»»

my CommonIntermediate:D   $common-obj-global   = CommonIntermediate.new;
my GrammarBase   $grammar-base-global = GrammarBase;

sub init-common-obj-closure(CommonIntermediate:D $common-obj, IO::Handle:D $handle, Bool:D $debug, GrammarBase:D $grammar-base --> Bool:D) is export {
    $common-obj-global     = $common-obj;
    $handle-global         = $handle;
    $debug-global          = $debug;
    $grammar-base-global   = $grammar-base;
    return True;
}

role ScriptBase is export {
    has VarType       $.var        = const-var;
    has Perms:D       $.perms      = pmRead;
    has Variable      $.name       = Variable;
    method new(::?CLASS:U: VarType :$var = const-var, Perms:D :$perms = pmRead, Variable :$name = Variable) {
        $!var        = $var;
        $!perms      = $perms;
        $!name       = $name;
    }
    method get-var(::?CLASS:D:   --> VarType:D ) {
        return $!var;
    }
    method get-perms(::?CLASS:D:  --> Perms:D ) {
        return $!perms;
    }
    method get-name(::?CLASS:D:  --> Variable:D ) {
        return $!name;
    }
    method params-str(::?CLASS:D:  --> Str:D) {
        return qq<:var({$!var.Str}), :perms({$!perms.Str}), :name({$!name.Str})>;
    }
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<:var({$!var.raku}), :perms({$!perms.raku}), :name({$!name.raku})>;
    }
    method params-gist(::?CLASS:D:  --> Str:D) {
        return qq<:var({$!var.gist}), :perms({$!perms.gist}), :name({$!name.gist})>;
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'null';
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<Script.new({self.params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.params-gist})>;
    }
}

class FrameBase is Hash[ScriptBase, Variable] {
}

role Script does ScriptBase is export {
    has GrammarBase            $.grammar-base  = $grammar-base-global;
    has CommonIntermediate:D   $.common-obj    = $common-obj-global;
    has Bool:D                 $.debug         = $debug-global;
    has IO::Handle:D           $.handle        = $handle-global;
    method new(::?CLASS:U: VarType :$var = const-var, Perms:D :$perms = pmRead,
                                Variable :$name = Variable,
                                CommonIntermediate:D :$common-obj = CommonIntermediate.new,
                                IO::Handle:D :$handle = "/dev/null".IO.open( :append, :mode<rw>, :out-buffer(False)),
                                Bool:D :$debug = True) {
        self.ScriptBase::new(:$var, :$perms, :$name);
        $!common-obj = $common-obj;
        $!handle     = $handle;
        $!debug      = $debug;
    }
    method params-str(::?CLASS:D:  --> Str:D) {
        return qq<{self.ScriptBase::params-str}, {$!common-obj.Str}), :handle({$!handle.Str}), :debug({$!debug.Str})>;
    }
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<{self.ScriptBase::params-raku}, {$!common-obj.raku}), :handle({$!handle.raku}), :debug({$!debug.raku})>;
    }
    method params-gist(::?CLASS:D: --> Str:D) {
        return qq<{self.ScriptBase::params-gist}, {$!common-obj.gist}), :handle({$!handle.gist}), :debug({$!debug.gist})>;
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'null';
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<Script.new({self.params-raku})>;
    }
    method gist(--> Str:D) {
        return qq<({self.params-gist})>;
    }
    method common(::?CLASS:D:  --> CommonBase) {
        return $!common-obj;
    }
} # role Script is export #

role ObjBase does Script is export {
    has Bool:D        $.raku-class = True;
    has Bool:D        $.null       = False;
    has Definedness:D $.def        = '';
    method new(Bool:D :$raku-class = True, Bool:D :$null = True, 
                Definedness:D :$def = '', VarType:D :$var = const-var,
                Perms:D :$perms = pmRead, Variable :$name = Variable,
                CommonBase :$common-obj = CommonBase,
                IO::Handle :$handle = "/dev/null".IO.open( :append, :mode<rw>, :out-buffer(False)),
                Bool:D :$debug = True) {
        self.Script::new(:$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
        $!raku-class = $raku-class;
        $!null       = $null;
        $!def        = $def;
    }
    method params-str(::?CLASS:D: --> Str:D) {
        return qq<{self.Script::params-str}, :raku-class({$!raku-class.Str}), :null({$!null.Str}), :def({$!def.Str})>;
    }
    method params-raku(::?CLASS:D: --> Str:D) {
        return qq<{self.Script::params-raku}, :raku-class({$!raku-class.raku}), :null({$!null.raku}), :def({$!def.raku})>;
    }
    method params-gist(::?CLASS:D: --> Str:D) {
        return qq<{self.Script::params-gist}, :raku-class({$!raku-class.gist}), :null({$!null.gist}), :def({$!def.gist})>;
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<ObjBase.new({self.params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.params-gist})>;
    }
} # role ObjBase does Script is export #

role Obj[::Type = Multitype] does ObjBase is export {
    has Type          $.value = Type;
    has Type          $.type  = Type;
    method new(::?CLASS:U: Type            $value, 
                Bool:D        :$raku-class = True,
                Bool:D        :$null       = True, 
                Definedness:D :$def        = '',
                VarType:D     :$var        = const-var,
                Perms:D       :$perms      = pmRead,
                Variable      :$name       = Variable,
                CommonBase:D  :$common-obj = $common-obj-global,
                IO::Handle:D  :$handle     = $handle-global,
                Bool:D        :$debug      = $debug-global  --> Obj[Type]) {
        my $obj = self.bless(:$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug, :$raku-class, :$null, :$value, :type(Type));
        return $obj;
    }
    method params-str(::?CLASS:D: --> Str:D) {
        return qq<{$!value.Str}, {self.ObjBase::params-str}>;
    }
    method params-raku(::?CLASS:D: --> Str:D) {
        return qq<{$!value.raku}, {self.ObjBase::params-raku}>;
    }
    method params-gist(::?CLASS:D: --> Str:D) {
        return qq<{$!value.gist}, {self.ObjBase::params-gist}>;
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return Type.^name;
    }
    method val(::?CLASS:D: --> Type) {
        return $!value;
    }
    #proto infix:<~>(::T $lhs, Obj[Type] $rhs --> Str ) {*}
    multi method infix:<~>(::T $lhs, Obj[Type] $rhs --> Str) {
        return $lhs.Str ~ $rhs.value.Str;
    }

    multi method prefix:<~>(::?CLASS:D:  --> Str:D) {
        return $!value.Str;
    }
    multi method infix:<~>(::?CLASS:D: ::T $rhs --> Str:D) {
        return $!value.Str ~ $rhs.Str;
    }
    #`«««
    multi method infix:<~>(::?CLASS:D: Str() $rhs --> Str:D) {
        return $!value.Str ~ $rhs.Str;
    }
    multi method infix:<~>(::?CLASS:D: Obj[Type] $rhs --> Str:D) {
        return $!value.Str ~ $rhs.Str;
    }
    #»»»
    multi method infix:<~=>(::?CLASS:D: Str() $rhs --> Obj[Type]) {
        given Type {
           when Str      { $!value ~= $rhs; }
           when IO::Path { $!value = $!value.add($rhs); }
            default  {
                self.Script::common-obj.die-handle(qq<Error: left hand side is not a string.>);
            }
        }
        return self;
    }
    multi method infix:<~=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value ~= $rhs.value;
        return self;
    }
    multi method infix:<->(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value - $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<->(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value - $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<-=>(::?CLASS:D: Type() $rhs) {
        $!value -= $rhs;
        return self;
    }
    multi method infix:<-=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value -= $rhs.value;
        return self;
    }
    multi method infix:<+>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value + $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<+>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value + $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<+=>(::?CLASS:D: Type() $rhs) {
        $!value += $rhs;
        return self;
    }
    multi method infix:<+=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value += $rhs.value;
        return self;
    }
    multi method infix:</>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value / $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:</>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value / $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:</=>(::?CLASS:D: Type() $rhs) {
        $!value /= $rhs;
        return self;
    }
    multi method infix:</=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value /= $rhs.value;
        return self;
    }
    multi method infix:<*>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value * $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<*>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value * $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<*=>(::?CLASS:D: Type() $rhs) {
        $!value *= $rhs;
        return self;
    }
    multi method infix:<*=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value *= $rhs.value;
        return self;
    }
    multi method infix:<÷>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value ÷ $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<÷>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value ÷ $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<÷=>(::?CLASS:D: Type() $rhs) {
        $!value ÷= $rhs;
        return self;
    }
    multi method infix:<÷=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value ÷= $rhs.value;
        return self;
    }
    multi method infix:<×>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value × $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<×>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value × $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<×=>(::?CLASS:D: Type() $rhs) {
        $!value ×= $rhs;
        return self;
    }
    multi method infix:<×=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value ×= $rhs.value;
        return self;
    }
    multi method infix:<**>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value ** $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<**>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value ** $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<**=>(::?CLASS:D: Type() $rhs) {
        $!value **= $rhs;
        return self;
    }
    multi method infix:<**>(::T $lhs, Obj[Type] $rhs --> Str) {
        return $lhs.Str ** $rhs.value.Str;
    }
    multi method infix:<**=>(::?CLASS:D: Obj[Type] $rhs) {
        $!value **= $rhs.value;
        return self;
    }
    multi method infix:<**>(::?CLASS:D: Obj[Type] $rhs --> Type) {
        return mkObj($!value ** $rhs.value, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    multi method infix:<**>(::?CLASS:D: Type() $rhs --> Type) {
        return mkObj($!value ** $rhs, :raku-class(self.ObjBase::raku-class), :null(self.ObjBase::null),
                                                :def(self.ObjBase::def), :var(self.Script::var), :perms(self.Script::perms),
                                                :common-obj(self.Script::common-obj), 
                                                :handle(self.Script::handle), :debug(self.Script::debug));
    }
    method Str(--> Str:D) {
        with self {
            return $!value.Str;
        } else {
            return qq<Obj\[{Type.^name}\]>;
        }
    }
    method raku( --> Str:D) {
        with self {
            return qq<Obj\[{Type.^name}\].new({$!value.raku}, {self.params-raku})>;
        } else {
            return qq<Obj\[{Type.^name}\]>;
        }
    }
    method gist(--> Str:D) {
        with self {
            return qq<({$!value.gist}, {self.params-gist})>;
        } else {
            return qq<Obj\[{Type.^name}\]>;
        }
    }
} # role Obj[::Type = Multitype] does ObjBase is export #

#`«««
proto infix:<~>(::T1 $lhs, ::T2 $rhs) {*}

multi sub infix:<~>(::T1 $lhs, Obj $rhs --> Str:D) {
    return $lhs.Str ~ $rhs.value.Str;
}
#»»»

role Klass[::Type = Multitype] does ObjBase is export {
    has Type          $.value      = Type;
    has Type          $.type       = Type;
    method new(::?CLASS:U: Bool:D           :$raku-class = True, Perms:D :$perms = pmRead,
                    Variable     :$name       = Variable,
                    CommonObj:D  :$common-obj = $common-obj-global,
                    IO::Handle:D :$handle     = $common-obj-global,
                    Bool:D       :$debug      = $debug-global    --> Klass:D) {
        self.bless(:$raku-class, :null(True), :def('U'), :var(class-def), :$perms, :$name, :$common-obj, :$handle, :$debug, :value(Type), :type(Type));
    }
    method type-name(::?CLASS:D: --> Str:D) {
        self.handle.say: qq<Klass[{Type.^name}].type-name> if self.debug;
        return Type.^name;
    }
    method infix:<*=>(::?CLASS:D: Type() $rhs) {
        $!value *= $rhs;
        return $!value;
    }
    method params-str(::?CLASS:D: --> Str:D) {
        my Str:D $params = qq<{$!value.Str}, :raku-class({self.Script::raku-class.Str}), :perms({self.Script::perms.Str})>;
        return qq<{$params}, :name({self.Script::name.Str}), :handle({self.Script::handle.Str}), :debug({self.Script::debug.Str})>;
    }
    method params-raku(::?CLASS:D: --> Str:D) {
        my Str:D $params = qq<{$!value.raku}, :raku-class({self.Script::raku-class.raku}), :perms({self.Script::perms.raku})>;
        return qq<{$params}, :name({self.Script::name.raku}), :handle({self.Script::handle.raku}), :debug({self.Script::debug.raku})>;
    }
    method params-gist(::?CLASS:D: --> Str:D) {
        my Str:D $params = qq<{$!value.gist}, :raku-class({self.Script::raku-class.gist}), :perms({self.Script::perms.gist})>;
        return qq<{$params}, :name({self.Script::name.gist}), :handle({self.Script::handle.gist}), :debug({self.Script::debug.gist})>;
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<Klass.new({self.params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.params-gist})>;
    }
} # role Klass[::Type = Multitype] does ObjBase is export #

class Frame is FrameBase does Script is export {
    method new(::?CLASS:U: 
           VarType:D     :$var        = frame-var,
           Perms:D       :$perms      = pmRWX,
           Variable      :$name       = Variable,
           CommonObj:D   :$common-obj = $common-obj-global,
           IO::Handle:D  :$handle     = $handle-global,
           Bool:D        :$debug      = $debug-global,
                         *@args) {
        # Allocate the concrete Frame instance and initialize Script attributes
        my $obj = self.bless(:$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
        
        # Initialize the underlying Hash storage on the new instance
        my @result = $obj.common.convert-array-to-internal-format(@args) if @args;
        $obj.STORE(@result, :INITIALIZE) if @args;
        
        return $obj;
    }
    method common(::?CLASS:D:  --> CommonBase) {
        return self.Script::common;
    }
    method new-from-hash(::?CLASS:U: 
                               %hash where { %hash ~~ Hash && (%hash !~~ Script) } = Hash.new, 
                 VarType:D    :$var                                                          = frame-var,
                 Perms:D      :$perms                                                        = pmRWX,
                 Variable     :$name                                                         = Variable,
                 CommonBase:D :$common-obj                                                   = $common-obj-global,
                 IO::Handle:D :$handle                                                       = $handle-global,
                 Bool:D       :$debug                                                        = $debug-global, 
                 Bool:D       :$convert                                                      = True          --> Frame ) {
        # Allocate the concrete instance first
        my $obj = self.bless(:$var, :$perms, :$name, :$common-obj, :$handle, :$debug);

        my Str:D      $name_ = $name;
        $name_ ~~ s/ ^ [ $sigil ] //;
        my Variable:D $frame-name  = "\%{$name_}";
        my %result;
        with $obj.Script::common-obj {
            if $convert {
                %result := $obj.Script::common-obj.convert-hash-to-internal-format(%hash, $frame-name);
            } else {
                %result = %hash;
            }
        } else {
            # TODO: fill this in #
        }
        $obj.STORE(%result, :INITIALIZE) if %result;

        return $obj;
    }
    method new-from-frame(::?CLASS:U: %frame where { %frame ~~ Frame } = FrameBase.new(:common-obj($common-obj-global), :handle($handle-global), :debug($handle-global)),
                 CommonBase:D :$common-obj = $common-obj-global,
                 IO::Handle:D :$handle     = $handle-global,
                 Bool:D       :$debug      = $debug-global --> Frame) { 
        # Allocate the concrete instance first
        my $obj = self.bless(:var(%frame.var), :perms(%frame.perms), :name(%frame.name), :$common-obj, :$handle, :$debug);

        $obj.STORE(%frame, :INITIALIZE);

        return $obj;
    }
    method Frame(::?CLASS:D:  --> Frame:D ) {
        return self;
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'Variable:D(Script:D)';
    }
    method get-var(::?CLASS:D:   --> VarType:D ) {
        return self.ScriptBase::get-var();
    }
    method get-perms(::?CLASS:D:  --> Perms:D ) {
        return self.ScriptBase::get-perms;
    }
    method get-name(::?CLASS:D:  --> Variable:D ) {
        return self.ScriptBase::get-name;
    }
    method Str(--> Str:D) {
        with self {
            return qq<\{{self.Hash::Str}\}>;
        } else {
            return qq<Frame>;
        }
    }
    method raku(--> Str:D) {
        with self {
            return qq<Frame.new-from-hash({self.Hash::raku}, {self.Script::params-raku})>;
        } else {
            return qq<Frame>;
        }
    }
    method gist(--> Str:D) {
        with self {
            return qq<({self.Hash::gist}, {self.Script::params-gist})>;
        } else {
            return qq<Frame>;
        }
    }
} # class Frame is Hash[Variable:D, Script:D] does Script is export #

class SymbolTable is Array[Frame] does Script is export {

    method new(::?CLASS:U: Bool:D :$raku-class = True,
                Bool:D            :$null       = True, 
                Definedness:D     :$def        = 'D',
                VarType:D         :$var        = const-var,
                Perms:D           :$perms      = pmRead,
                Variable          :$name       = Variable,
                CommonObj:D       :$common-obj = $common-obj-global,
                IO::Handle:D      :$handle     = $handle-global,
                Bool:D            :$debug      = $debug-global, *@args --> SymbolTable:D) {
        # Allocate the concrete instance first
        my $obj = self.bless(:$var, :$raku-class, :$null, :$def, :$perms, :$name, :$common-obj, :$handle, :$debug);
        # Initialize the underlying Array storage on the new instance
        $obj.STORE(@args, :INITIALIZE) if @args;
        return $obj;
    }
    method new-from-hash(::?CLASS:U:                   %hash where { %hash ~~ Hash && (%hash !~~ Script) }, 
                                        Bool:D        :$raku-class = True,
                                        Bool:D        :$null       = True, 
                                        Definedness:D :$def        = 'D',
                                        VarType:D     :$var        = const-var,
                                        Perms:D       :$perms      = pmRead,
                                        Variable      :$name       = Variable,
                                        CommonBase:D  :$common-obj = $common-obj-global,
                                        IO::Handle:D  :$handle     = $handle-global,
                                        Bool:D        :$debug      = $debug-global --> SymbolTable:D) {
        # Allocate the concrete instance first
        my $obj = self.bless(:$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
        # Initialize the underlying Array storage on the new instance
        my @args;
        with $common-obj {
            my %frame := $obj.common-obj.convert-to-internal-format(%hash);
            @args.push:  %frame;
            $obj.STORE(@args, :INITIALIZE) if @args;
        }
        return $obj;
    }
    method reverse(::?CLASS:D:   --> List) {
        return @(self.Array::reverse());
    }
    method Array(::?CLASS:D:   --> Array) {
        return self.Array::Array;
    }
    method elems(::?CLASS:D:  --> Int:D) {
        return self.Array::elems();
    } 
    method AT-POS(::?CLASS:D:  \position ) {
        return self.Array::AT-POS(position);
    }
    method EXISTS-POS(::?CLASS:D:  \position --> Bool:D ) {
        return self.Array::EXISTS-POS(position);
    }
    method STORE(::?CLASS:D:  \values, :$INITIALIZE ) {
        return self.Array::STORE(values, :$INITIALIZE);
    }
    method iterator(::?CLASS:D:  --> Iterator:D) {
        return self.Array::iterator();
    }
    method flat(::?CLASS:D:  --> Iterable) {
        return self.Array::flat();
    }
    method lazy(::?CLASS:D:  --> Iterable) {
        return self.Array::lazy();
    }
    method hyper(::?CLASS:D:  Int(Cool) :$batch = 64, Int(Cool) :$degree = Kernel.cpu-cores - 1) {
        return self.Array::hyper(:$batch, :$degree);
    }
    method race(::?CLASS:D:  Int(Cool) :$batch = 64, Int(Cool) :$degree = 4 --> Iterable) {
        return self.Array::race(:$batch, :$degree);
    }
    method push-exactly(::?CLASS:D:  $target, int $count --> Mu) {
        return self.Array::push-exactly($target, $count);
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'SymbolTable';
    }
    method SymbolTable(--> SymbolTable){
        return self;
    }
    method Str(--> Str:D) {
        with self {
            return qq<{self.Array::Str}>;
        } else {
            return 'SymbolTable';
        }
    }
    method raku(--> Str:D) {
        with self {
            return qq<SymbolTable.new({self.Array::raku}, :grammar-base({$!grammar-base.raku}), {self.Script::params-raku})>;
        } else {
            return 'SymbolTable';
        }
    }
    method gist(--> Str:D) {
        with self {
            return qq<({self.Array::gist}, :grammar-base({$!grammar-base.gist}), {self.Script::params-gist})>;
        } else {
            return 'SymbolTable';
        }
    }
} # class SymbolTable is Array[Frame] is export #

class ArrayObj is Array does ObjBase is export {
    has $.type   = Array;
    method new(::?CLASS:U: @array where { @array[0] !~~ rx/ ^ [ 'sub' || 'cmds' || 'scope' ] $ / },
                Bool:D            :$raku-class = True, Bool:D :$null = False, 
                Definedness:D     :$def        = '',
                VarType:D         :$var        = array-var,
                Perms:D           :$perms      = pmRead, Variable :$name = Variable,
                CommonObj:D       :$common-obj = $common-obj-global,
                IO::Handle:D      :$handle     = $handle-global,
                Bool:D            :$debug      = $debug-global               --> ArrayObj:D) {
        my $obj = self.bless(:$var, :$perms, :$name, :$common-obj, :$handle, :$debug, :$raku-class, :$null, :$def, :type(Array));
        $obj.STORE(@array, :INITIALIZE);
        return $obj;
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.Array::Str}, {self.ObjBase::params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<ArrayObj.new({self.Array::raku}, {self.ObjBase::params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.Array::gist} {self.ObjBase::params-gist})>;
    }
} # class ArrayObj is Array does ObjBase is export  #

class HashObj is Hash does ObjBase is export {
    has $.type   = Hash;
    method new(::?CLASS:U: %hash where { %hash ~~ Hash },
                Bool:D            :$raku-class = True,
                Bool:D            :$null       = False, 
                Definedness:D     :$def        = '',
                VarType:D         :$var        = hash-var,
                Perms:D           :$perms      = pmRead,
                Variable          :$name       = Variable,
                CommonObj:D       :$common-obj = $common-obj-global,
                IO::Handle:D      :$handle     = $handle-global,
                Bool:D            :$debug      = $debug-global    --> HashObj:D) {
        my $obj = self.bless(:$var, :$perms, :$name, :$common-obj, :$handle, :$debug, :$raku-class, :$null, :$def, :type(Hash));
        $obj.STORE(%hash, :INITIALIZE);
        return $obj;
    }
    method Hash(::?CLASS:D: --> Hash) {
        return self.Hash::Hash;
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'HashObj';
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.Hash::Str}, {self.ObjBase::params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<HashObj.new({self.Hash::raku}, {self.ObjBase::params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.Hash::gist}, {self.ObjBase::params-gist})>;
    }
} # class HashObj is Hash does ObjBase is export #

class Fun is Array does Callable does ObjBase is export {
    method new(::?CLASS:U: @code where { @code[0] ~~ rx/ ^ [ 'sub' || 'cmds' || 'scope' ] $ / },
                Bool:D        :$raku-class = True,
                Bool:D        :$null       = False, 
                Definedness:D :$def        = '',
                Perms:D       :$perms      = pmRX,
                Variable      :$name       = Variable,
                CommonBase:D  :$common-obj = $common-obj-global,
                IO::Handle:D  :$handle     = $handle-global,
                Bool:D        :$debug      = $debug-global --> Fun:D) {
        my $obj = self.bless(:var(function), :$perms, :$name, :$common-obj, :$handle, :$debug, :$raku-class, :$null, :$def);
        $obj.STORE(@code, :INITIALIZE);
        return $obj;
    }
    method code(::?CLASS:D: --> Array) {
        return self.Array::Array;
    }
    method Execute-frame(::?CLASS:D: @code, %frame where { %frame ~~ Frame }, *@rest) {
        # TODO: fill this in #
    }
    method Execute-hashObj(::?CLASS:D: @code, %hash where { %hash ~~ HashObj }, *@rest) {
        # TODO: fill this in #
    }
    method Execute-code(::?CLASS:D: @code, *@rest) {
        # TODO: fill this in #
    }
    multi method CALL-ME(::?CLASS:D: %frame where { %frame ~~ Frame }, *@rest) {
        self.Execute-frame(self.Array::Array, %frame, |@rest);
    }
    multi method CALL-ME(::?CLASS:D: %frame where { %frame ~~ HashObj }, *@rest) {
        self.Execute-hashObj(self.Array::Array, %frame, |@rest);
    }
    multi method CALL-ME(::?CLASS:D: *@rest) {
        self.Execute-code(self.Array::Array, |@rest);
    }
    method type-name(::?CLASS:D: --> Str:D) {
        return 'Code';
    }
    method Str(::?CLASS:D: --> Str:D) {
        return qq<({self.Array::Str}, {self.ObjBase::params-str})>;
    }
    method raku(::?CLASS:D: --> Str:D) {
        return qq<Fun.new({self.Array::raku}, {self.ObjBase::params-raku})>;
    }
    method gist(::?CLASS:D: --> Str:D) {
        return qq<({self.Array::gist}, {self.ObjBase::params-gist})>;
    }
} # class Fun is Array does Callable does ObjBase is export #

class Unknown {
    method Str(::?CLASS:D: --> Str:D) {
        return 'Unknown';
    }
    method raku(::?CLASS:D: --> Str:D) {
        return 'Unknown.new()';
    }
    method gist(::?CLASS:D: --> Str:D) {
        return 'Unknown';
    }
}

sub mkObj(::T $value,
                Bool:D        :$raku-class = True,
                Bool:D        :$null       = False, 
                Definedness:D :$def        = 'D',
                VarType:D     :$var        = const-var,
                Perms:D       :$perms      = pmRead,
                Variable      :$name       = Variable,
                CommonObj:D   :$common-obj = $common-obj-global, 
                IO::Handle:D  :$handle     = $handle-global, Bool:D :$debug = $debug-global --> Obj[T]) is export {
    return Obj[T].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
}

sub mkKlass(::T $value,
            Bool:D       :$raku-class = True,
            Variable     :$name       = Variable,
            CommonObj:D  :$common-obj = $common-obj-global, 
            IO::Handle:D :$handle     = $handle-global,
            Bool:D       :$debug      = $debug-global --> Klass) is export {
    return Klass[T].new(:$raku-class, :null(True), :def('U'), :var(class-def), :perms(pmRead), :$name, :$common-obj, :$handle, :$debug);
}

role GrammarBase is export {
    has CommonIntermediate:D   $.common-obj is rw    = $common-obj-global;

    method eval-expr(::?CLASS:D: Str:D $expr is copy, IO::Handle:D :$handle = self.get-handle, Bool:D :$debug = self.get-debug() --> Str:D) {
        my %arg1 = name => '$expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => 'self',  value => self,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        self.dd-handle(|@args) if self.get-debug;
        return $!common-obj.eval-expr($expr, :$handle, :$debug);
    }
    method get-handle(::?CLASS:D: --> IO::Handle:D) {
        return $!common-obj.get-handle;
    }
    method get-debug(::?CLASS:D: --> Bool:D) {
        return $!common-obj.get-debug;
    }
}

class CommonObj is SymbolTable is CommonIntermediate is export {
    has GrammarBase  $.grammar-base     is rw = GrammarBase;
    
    method new(::?CLASS:U:    :%meta,
                Str:D         :$log           = '/dev/tty',
                IO::Handle:D  :$handle        = '/dev/null'.IO.open( :append, :mode<rw>, :out-buffer(False)),
                Bool:D        :$debug         = False,
                UInt:D        :$parse-max     = 30,
                GrammarBase   :$grammar-base  = GrammarBase,
                *@slurpy  --> CommonObj:D) {
        my $obj   = self.bless(:%meta, :$log, :$handle, :$debug, :$parse-max, :$grammar-base);
        $obj.STORE(@slurpy, :INITIALIZE);
        return $obj;
    }

    method start(::?CLASS:D: --> Bool) {
        
        $!grammar-base.common-obj = self with $!grammar-base;
        my CommonIntermediate:D $common-obj = self;
        my IO::Handle:D         $handle     = self.get-handle;
        my Bool:D               $debug      = self.get-debug;
        my %meta = self.meta;
        my %arg1 = name => '%meta', value => %meta, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        self.dd-handle(|@args) if self.get-debug;
        unless %meta<actions>:exists {
            self.get-handle.say: q<Error: $!meta<actions> doesn't exist!!!!>;
            return False;
        }
        my Variable:D $frame-name = '%base-frame';
        my %actions := self.convert-to-internal-format(%meta<actions>, $frame-name);
        my %vars    := %actions<%vars>;
        #self.symbol-table-add(Frame.new-from-frame(%actions, :$common-obj, :$handle, :$debug)); 
        self.symbol-table-add(%actions); 
        #self.symbol-table-add(Frame.new-from-frame(%vars, :$common-obj, :$handle, :$debug)); 
        self.symbol-table-add(%vars); 
        my %arg2 = name => 'self.Array', value => self.Array, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => 'self.Str',   value => self.Str,   place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        @args = %arg2, %arg3;
        self.dd-handle(|@args) if $debug;
        return True;
    }

    method reverse(::?CLASS:D:   --> List) {
        return @(self.SymbolTable::reverse());
    }
    method Array(::?CLASS:D:  --> Array) {
        return self.SymbolTable::Array;
    }
    method elems(::?CLASS:D:   --> Int:D)  {
        return self.SymbolTable::elems();
    }
    method AT-POS(::?CLASS:D:  \position ) {
        return self.SymbolTable::AT-POS(position);
    }
    method EXISTS-POS(::?CLASS:D:  \position  --> Bool:D ) {
        return self.SymbolTable::EXISTS-POS(position);
    }
    method STORE(::?CLASS:D:  \names, :$INITIALIZE ) {
        return self.SymbolTable::STORE(names, :$INITIALIZE);
    }
    method iterator(::?CLASS:D:  --> Iterator:D) {
        return self.SymbolTable::iterator();
    }
    method flat(::?CLASS:D:  --> Iterable) {
        return self.SymbolTable::flat();
    }
    method lazy(::?CLASS:D:  --> Iterable) {
        return self.SymbolTable::lazy();
    }
    method hyper(::?CLASS:D:  Int(Cool) :$batch = 64, Int(Cool) :$degree = Kernel.cpu-cores - 1) {
        return self.SymbolTable::hyper(:$batch, :$degree);
    }
    method race(::?CLASS:D:  Int(Cool) :$batch = 64, Int(Cool) :$degree = 4 --> Iterable) {
        return self.SymbolTable::race(:$batch, :$degree);
    }
    method params-str(::?CLASS:D:  --> Str:D) {
        return qq<{self.SymbolTable::Str}, {self.CommonBase::get-meta.Str}, :grammar-base({$!grammar-base.Str}), :params({self.CommonBase::params-str})>;
    }
    method Str( --> Str:D) {
        with self {
            return qq<{self.SymbolTable::Str}>;
        } else {
            return qq<CommonObj>;
        }
    }
    method params-raku(::?CLASS:D:  --> Str:D) {
        return qq<{self.SymbolTable::raku}, {self.CommonBase::get-meta.raku}, :grammar-base({$!grammar-base.raku}), {self.CommonBase::params-raku}>;
    }
    method raku( --> Str:D) {
        with self {
            return qq<CommonObj.new({self.SymbolTable::raku}, {self.params-raku})>;
        } else {
            return qq<CommonObj>;
        }
    }
    method params-gist(::?CLASS:D:  --> Str:D) {
        return qq<{self.SymbolTable::gist}, {self.CommonBase::get-meta.gist}, :grammar-base({$!grammar-base}), {self.CommonBase::params-gist}>;
    }
    method gist( --> Str:D) {
        with self {
            return qq<({self.params-gist})>;
        } else {
            return qq<CommonObj>;
        }
    }

    method eval-expr(::?CLASS:D: Str:D $expr --> Str:D) {
        without $!grammar-base {
            my %arg1 = name => '$expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2;
            self.dd-handle(|@args) if self.get-debug;
            self.die-handle(qq<cannot proccced as \$!grammar-base is not set.>);
        }
        my %arg1 = name => '$expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => 'self',  value => self,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        self.dd-handle(|@args) if self.get-debug;
        return $!grammar-base.eval-expr($expr);
    }

    method resolve(::?CLASS:D: Str:D $result --> Str:D) {
        return self.eval-expr($result);
    }

    method SymbolTable(::?CLASS:D: --> SymbolTable) {
        self.SymbolTable::SymbolTable;
    }

    method convert-hash-to-internal-format(::?CLASS:D: %hash, Str $frame-name --> Frame:D) {
        unless %hash ~~ Hash && (%hash !~~ ScriptBase) && (%hash !~~ FrameBase) {
            self.die-handle(qq<Error: \%hash must be a Hash and not a ScriptBase and not a FrameBase in {&?ROUTINE.name}>);
        }
        my %arg = name => '%hash', value => %hash, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args_;
        @args_.push:  %arg;
        self.dd-handle(|@args_) if self.CommonBase::get-debug;
        if %hash ~~ Script {
            return %hash;
        }
        unless $frame-name ~~ Variable {
            self.die-handle(qq<Error: \$frame-name must be a Variable in {&?ROUTINE.name} got $frame-name>);
        }
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D           $handle     = self.get-handle;
        my Bool:D                 $debug      = self.get-debug;
        my %result := Frame.new( :name($frame-name), :$common-obj, :$handle, :$debug);
        for %hash.keys -> $key {
            my Variable:D $name       = $key;
            my Perms:D    $perms      = pmRead;
            my VarType:D  $var        = const-var;
            my Bool:D     $raku-class = True;
            given %hash{$key} {
                when Str {
                    if %hash{$key} ~~ rx/ ^ \s* $ / {
                        my Str           $value = %hash{$key}.Str;
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        with $value {
                            $null = False;
                            $def  = 'D';
                        }
                        my %arg1 = name => '$key', value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg2 = name => "$key", value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my @args = %arg1, %arg2, %arg3;
                        self.dd-handle(|@args);
                        (temp $var)  = variable;
                        %result{$key} = Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                        next;
                    }
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $variable $ /;
                    if isNumeric(%hash{$key}).Bool {
                        given (%hash{$key}).Numeric {
                            when Int {
                                self.CommonBase::get-handle.say: "$?FILE\[$?LINE\] ({&?ROUTINE.name}):";
                                my Int           $value = %hash{$key}.Int;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[Int].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Rat {
                                my Rat           $value = %hash{$key}.Rat;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when FatRat {
                                my FatRat           $value = %hash{$key}.FatRat;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[FatRat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Num {
                                my Num           $value = %hash{$key}.Num;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[Num].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Complex {
                                my Complex           $value = %hash{$key}.Complex;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[Complex].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            default {
                                my Str           $value = %hash{$key}.Str;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                %result{$key} = Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                        } # given %hash{$key} #
                    } elsif %hash{$key} ~~ rx/ ^ [ '<' $<body> = [ .* ] '>' ] $ / {
                        if isNumeric(~$<body>).Bool {
                            given (~$<body>).Numeric {
                                when Int {
                                    my Int           $value = (~$<body>).Int;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    %result{$key} =  Obj[Int].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Rat {
                                    my Rat $value = (~$<body>).Rat;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    %result{$key} =  Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Num {
                                    my Num $value = (~$<body>).Num;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    %result{$key} =  Obj[Num].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Complex {
                                    my Complex $value = (~$<body>).Complex;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    %result{$key} =  Obj[Complex].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                default {
                                    my Str $value = self.resolve((~$<body>).Str);
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    %result{$key} =  Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                            } # given %hash{$key} #
                        } else { # if isNumeric(~$<body>).Bool #
                            my Str $value = self.eval-expr(%hash{$key}.Str);
                            my Bool:D        $null  = True;
                            my Definedness:D $def   = 'U';
                            with $value {
                                $null = False;
                                $def  = 'D';
                            }
                            my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my @args = %arg1, %arg2, %arg3;
                            self.dd-handle(|@args);
                            # TODO: finish this #
                            %result{$key} = Obj[Str].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                        }
                    } else { # if isNumeric(%hash{$key}).Bool ... elsif %hash{$key} ~~ rx/ ^ '<' $<body> = [ .* ] '>' $ / #
                        my Str $value = self.eval-expr(%hash{$key}.Str);
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        with $value {
                            $null = False;
                            $def  = 'D';
                        }
                        # TODO: finish this #
                        %result{$key} = Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                    }
                } # when Str #
                when Int {
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $variable $ /;
                    my Int $value = %hash{$key}.Int;
                    my Bool:D        $null  = True;
                    my Definedness:D $def   = 'U';
                    with $value {
                        $null = False;
                        $def  = 'D';
                    }
                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2, %arg3;
                    self.dd-handle(|@args);
                    %result{$key} = Obj[Int].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when Rat {
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $variable $ /;
                    my Rat $value = %hash{$key}.Rat;
                    my Bool:D        $null  = True;
                    my Definedness:D $def   = 'U';
                    with $value {
                        $null = False;
                        $def  = 'D';
                    }
                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2, %arg3;
                    self.dd-handle(|@args);
                    %result{$key} = Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when Num {
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $variable $ /;
                    my Num $value = %hash{$key}.Num;
                    my Bool:D        $null  = True;
                    my Definedness:D $def   = 'U';
                    with $value {
                        $null = False;
                        $def  = 'D';
                    }
                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2, %arg3;
                    self.dd-handle(|@args);
                    %result{$key} = Obj[Num].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when Bool {
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $variable $ /;
                    my Bool $value = %hash{$key}.Bool;
                    my Bool:D        $null  = True;
                    my Definedness:D $def   = 'U';
                    with $value {
                        $null = False;
                        $def  = 'D';
                    }
                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2, %arg3;
                    self.dd-handle(|@args);
                    %result{$key} = Obj[Bool].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when Hash {
                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => $key, value => %hash{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args =  %arg1, %arg2;
                    self.dd-handle(|@args);
                    my %value_ = %hash{$key};
                    if all %value_<value type-name null def var perms>:exists  {
                        #`«««#######################################
                        #                                          #
                        #    It is a script variable already so    #
                        #    we check it for sanity and then       #
                        #    load it, after converting the value   #
                        #    field to Raku values of the right     #
                        #    type.                                 #
                        #                                          #
                        #########################################»»»
                        given $key {
                            when rx/ ^ '$' [ $twigil ]? $id-pattern $/ {
                                given %value_<type-name> {
                                    when 'Str' {
                                        my Str           $value = %value_<value>;
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Rat:D") if %value_<def> eq 'D'; 
                                            $value = Str;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Rat:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                        %hash{$key}<value> = $value;
                                        %hash{$key}<name>  = $key;
                                    } # when 'Str' #
                                    when 'Int' {
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: value is not Numeric") unless isNumeric(%value_<value>).Bool; 
                                        my Int           $value = %value_<value>.Int;
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Rat:D") if %value_<def> eq 'D'; 
                                            $value = Int;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Rat:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Int].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Int' #
                                    when 'Rat' {
                                        my Rat           $value = %value_<value>.Rat;
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Rat:D") if %value_<def> eq 'D'; 
                                            $value = Rat;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Rat:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                        %hash{$key}<value> = $value;
                                        %hash{$key}<name>  = $key;
                                    } # when 'Rat' #
                                    when 'FatRat' {
                                        my FatRat $value = %value_<value>.FatRat;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type FatRat:D") if %value_<def> eq 'D';
                                            $value = FatRat;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type FatRat:U") if %value_<def> eq 'U';
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[FatRat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'FatRat' #
                                    when 'Num' {
                                        my Num $value = %value_<value>.Num;
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Num:D") if %value_<def> eq 'D'; 
                                            $value = Num;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Num:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Num].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Num' #
                                    when 'Complex' {
                                        my Complex $value = %value_<value>.Complex;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Complex:D") if %value_<def> eq 'D'; 
                                            $value = Complex;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Complex:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Complex].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Complex' #
                                    when 'IntStr' {
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: value is not Numeric") unless isNumeric(%value_<value>).Bool; 
                                        my IntStr $value = %value_<value>.IntStr;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type IntStr:D") if %value_<def> eq 'D'; 
                                            $value = IntStr;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type IntStr:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[IntStr].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'IntStr' #
                                    when 'NumStr' {
                                        my NumStr $value = %value_<value>.NumStr;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type NumStr:D") if %value_<def> eq 'D'; 
                                            $value = NumStr;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type NumStr:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[NumStr].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'NumStr' #
                                    when 'RatStr' {
                                        my RatStr $value = %value_<value>.RatStr;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type RatStr:D") if %value_<def> eq 'D'; 
                                            $value = RatStr;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type RatStr:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[RatStr].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'RatStr' #
                                    when 'ComplexStr' {
                                        my ComplexStr $value = %value_<value>.ComplexStr;
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type ComplexStr:D") if %value_<def> eq 'D'; 
                                            $value = ComplexStr;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type ComplexStr:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[ComplexStr].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'ComplexStr' #
                                    when 'Hash' { 
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: Hash in a scaler is not supported.");
                                        #`«««
                                        my %value = %value_<value>.Hash;
                                        if %value_<null> {
                                            if %value_<def> eq 'D' {
                                                self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Hash:D");
                                            } 
                                            $value = Hash;
                                        } else {
                                            #%hash{$key}<value> = $value; # redundant #
                                            next;
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with %value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = HashObj.new(%value, :$raku-class, :$null, :$def, :$var, :$perms, :$name);
                                        #»»»
                                    } # when 'Hash' #
                                    when 'Array' {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: Array in a scaler is not supported.");
                                        #`«««
                                        my @value = %value_<value>.Array;
                                        if %value_<null> {
                                            if %value_<def> eq 'D' {
                                                self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Hash:D");
                                            } 
                                            $value = Hash;
                                        } else {
                                            #%hash{$key}<value> = $value; # redundant #
                                            next;
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with @value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = ArrayObj.new(@value, :$raku-class, :$null, :$def, :$var, :$perms, :$name);
                                        #»»»
                                    } # when 'Array' #
                                    when 'Collation' {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        my Collation $value = %value_<value>.Collation;
                                        if %value_<null> {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: null value cannot exist in variable with type Str:D") if %value_<def> eq 'D'; 
                                            $value = Collation;
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: defined value cannot exist in variable with type Str:U") if %value_<def> eq 'U'; 
                                        }
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with $value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = Obj[Collation].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Collation' #
                                    default {
                                    }
                                } # given %value_<type> #
                            } # when rx/ ^ '$' [ $twigil ]? $id-pattern $/ #
                            when rx/ ^ '%' [ $twigil ]? $id-pattern $ / {
                                given %value_<type-name> {
                                    when 'Array' {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<value> ~~ Array  {
                                            my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my @args =  %arg1, %arg2, %arg3;
                                            self.dd-handle(|@args);
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: type-name doesn't match value type!!!!");
                                        }
                                        my               @value = %value_<value>.Array;
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with @value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = ArrayObj.new(@value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Array' #
                                    default {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: type-name doesn't match variable type!!!!");
                                    }
                                } # given %value_<type-name> #
                            } # when rx/ ^ '@' [ $twigil ]? $id-pattern $ / #
                            when rx/ ^ '@' [ $twigil ]? $id-pattern $ / {
                                given %value_<type-name> {
                                    when 'Array' {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        if %value_<value> ~~ Array  {
                                            my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                            my @args =  %arg1, %arg2, %arg3;
                                            self.dd-handle(|@args);
                                        } else {
                                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: type-name doesn't match value type!!!!");
                                        }
                                        my               @value = %value_<value>.Array;
                                        my Bool:D        $null  = True;
                                        my Definedness:D $def   = 'U';
                                        with @value {
                                            $null = False;
                                            $def  = 'D';
                                        }
                                        (temp $var)        = str2varType(%value_<var>);
                                        (temp $perms)      = str2Perms(%value_<perms>);
                                        (temp $raku-class) = ?%value_<raku-class>;
                                        %result{$key} = ArrayObj.new(@value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                    } # when 'Array' #
                                    default {
                                        my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                        my @args =  %arg1, %arg2, %arg3;
                                        self.dd-handle(|@args);
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: type-name doesn't match variable type!!!!");
                                    }
                                } # given %value_<type-name> #
                            } # when rx/ ^ '@' [ $twigil ]? $id-pattern $ / #
                            when rx/ ^ $function-variable $ / {
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => %value_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => $key, value => %value_<value>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args =  %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                self.die-handle("Error: cannot have a Hash as a function {$key} should be {$key.subst(rx/ ^ '&' /, '%')} or {$key.subst(rx/ ^ '&' [ $sigil ]? /, '')}!!!");
                            } # when rx/ ^ '&' [ $twigil ]? $id-pattern $ / #
                        } # given $key #
                    } else { # if all %value_<value type-name null def var perms>:exists else ... #
                        my %arg1 = name => $key, value => $key,           place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg2 = name => $key, value => %value_,        place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg3 = name => self, value => self,           place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my @args =  %arg1, %arg2, %arg3;
                        self.dd-handle(|@args);
                        #`«««**************************************
                        #                                         #
                        #    it's just an arbitrary hash not a    #
                        #    install script var so use as the     #
                        #    value field                          #
                        #                                         #
                        #***************************************»»»
                        my $msg = q<Error: Hash variables should be of the form '%' [ $twigil ]? $id-pattern >;
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ $msg) unless $key ~~ rx/ ^ '%' [ $twigil ]? $id-pattern $ /;
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        with %value_ {
                            $null = False;
                            $def  = 'D';
                        }
                        (temp $var)   = variable;
                        (temp $perms) = pmRW;
                        %result{$key} = HashObj.new(%value_, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug );
                        next;
                    } # if all %value_<value type-name null definedness var perms>:exists ... else ... #
                } # when Hash #
                when Array {
                    my @value = @(%hash{$key});
                        my %arg1 = name => $key, value => $key,      place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg2 = name => $key, value => @value,    place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg3 = name => $key, value => @value[0], place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg4 = name => self, value => self,      place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my @args =  %arg1, %arg2, %arg3, %arg4;
                        self.dd-handle(|@args);
                    if @value[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ / {
                        my $msg = q<Error: functions should be of the form rx/ ^ [ '&' [ $twigil ]? ]? $id-pattern $ / >;
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ $msg) unless $key ~~ rx/ ^ $function-variable $ /;
                        (temp $perms) = pmRX;
                        %result{$key} = Fun.new(@value, :$var, :$perms, :$name);
                    } else {
                        my $msg = q<Error: Array variables should be of the form '@' [ $twigil ]? $id-pattern >;
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ $msg) unless $key ~~ rx/ ^ '@' [ $twigil ]? $id-pattern $ /;
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        if @value {
                            $null = False;
                            $def  = 'D';
                        }
                        (temp $var)   = variable;
                        (temp $perms) = pmRW;
                        %result{$key} = ArrayObj.new(@value,  :$null, :$def,  :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                    }
                }
                when Script {
                    %result{$key} = %hash{$key};
                }
                default {
                    self.die-handle(qq<$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: unknown type  { .^name } how did you get that in json >);
                    my               $value = %hash{$key};
                    my Bool:D        $null  = True;
                    my Definedness:D $def   = 'U';
                    with $value {
                        $null = False;
                        $def  = 'D';
                    }
                    (temp $var)        = variable;
                    (temp $perms)      = pmRW;
                    my %arg1 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => 'self',   value => self,   place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2;
                    self.dd-handle(|@args) if self.get-debug;
                    %result{$key} = Obj[Multitype].new($value, :$raku-class, :$null, :$def,  :$var,  :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
            } # given %hash{$key} #
        } # for %hash.keys -> $key #
        if %result ~~ Frame {
            return %result;
        }
        return Frame.new-from-hash(%result, :name($frame-name), :$common-obj, :$handle, :$debug, :!convert);
    } # method convert-hash-to-internal-format(::?CLASS:D: %hash where { %hash ~~ Hash }, Variable $frame-name = Variable --> Frame:D)  #

    method convert-array-to-internal-format(::?CLASS:D: @array --> Array)  {
        my @result;
        my CommonObj:D   $common-obj  = self;
        my IO::Handle:D  $handle      = self.CommonBase::get-handle();
        my Bool:D        $debug       = self.get-debug;
        for @array.kv -> $key, $val {
            my Variable:D $name       = $key;
            my Perms:D    $perms      = pmRead;
            my VarType:D  $var        = const-var;
            my Bool:D     $raku-class = True;
            given $val {
                when Script { @result.push: $val; }
                when Str {
                    if $val ~~ rx/ ^ \s* $ / {
                        my Str           $value = $val.Str;
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        with $value {
                            $null = False;
                            $def  = 'D';
                        }
                        my %arg1 = name => '$key', value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg2 = name => "$key", value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                        my @args = %arg1, %arg2, %arg3;
                        self.dd-handle(|@args);
                        (temp $var)  = variable;
                        @result.push: Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                        next;
                    }
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: scalar hash should be of the form rx/ ^ '$' [ $twigil ]? $id-pattern $ / >) unless $key ~~ rx/ ^ $scalar-variable $ /;
                    if isNumeric($val).Bool {
                        given $val.Numeric {
                            when Int {
                                self.CommonBase::get-handle.say: "$?FILE\[$?LINE\] ({&?ROUTINE.name}):";
                                my Int           $value = $val.Int;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[Int].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Rat {
                                my Rat           $value = $val.Rat;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when FatRat {
                                my FatRat           $value = $val.FatRat;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[FatRat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Num {
                                my Num           $value = $val.Num;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[Num].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            when Complex {
                                my Complex           $value = $val.Complex;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[Complex].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                            default {
                                my Str           $value = $val.Str;
                                my Bool:D        $null  = True;
                                my Definedness:D $def   = 'U';
                                with $value {
                                    $null = False;
                                    $def  = 'D';
                                }
                                my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                my @args = %arg1, %arg2, %arg3;
                                self.dd-handle(|@args);
                                @result.push: Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                            }
                        } # given $val #
                    } elsif $val ~~ rx/ ^ [ '<' $<body> = [ .* ] '>' ] $ / {
                        if isNumeric(~$<body>).Bool {
                            given (~$<body>).Numeric {
                                when Int {
                                    my Int           $value = (~$<body>).Int;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    @result.push: Obj[Int].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Rat {
                                    my Rat $value = (~$<body>).Rat;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    @result.push: Obj[Rat].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Num {
                                    my Num $value = (~$<body>).Num;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    @result.push: Obj[Num].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                when Complex {
                                    my Complex $value = (~$<body>).Complex;
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    @result.push: Obj[Complex].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                                default {
                                    my Str $value = self.eval-expr((~$<body>).Str);
                                    my Bool:D        $null  = True;
                                    my Definedness:D $def   = 'U';
                                    with $value {
                                        $null = False;
                                        $def  = 'D';
                                    }
                                    my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my %arg3 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                                    my @args = %arg1, %arg2, %arg3;
                                    self.dd-handle(|@args);
                                    @result.push: Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                                }
                            } # given $val #
                        } else { # if isNumeric(~$<body>).Bool #
                            my Str $value = self.eval-expr($val.Str);
                            my Bool:D        $null  = True;
                            my Definedness:D $def   = 'U';
                            with $value {
                                $null = False;
                                $def  = 'D';
                            }
                            my %arg1 = name => $key, value => $key, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my %arg2 = name => $key, value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my %arg3 = name => $key, value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                            my @args = %arg1, %arg2, %arg3;
                            self.dd-handle(|@args);
                            # TODO: finish this #
                            @result.push: Obj[Str].new($value, :$raku-class, :$null, $def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                        }
                    } else { # if isNumeric($val).Bool ... elsif $val ~~ rx/ ^ '<' $<body> = [ .* ] '>' $ / #
                        my Str $value = self.eval-expr($val.Str);
                        my Bool:D        $null  = True;
                        my Definedness:D $def   = 'U';
                        with $value {
                            $null = False;
                            $def  = 'D';
                        }
                        # TODO: finish this #
                        @result.push: Obj[Str].new($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                    }
                } # when Str #
                when Int        {
                    my $int = Obj[Int].new($val, :$common-obj, :$handle, :$debug);
                    @result.push: $int;
                }
                when Rat        {
                    my $rat = Obj[Rat].new($val, :$common-obj, :$handle, :$debug);
                    @result.push: $rat;
                }
                when Num        {
                    my $num = Obj[Num].new($val, :$common-obj, :$handle, :$debug);
                    @result.push: $num;
                }
                when Complex    {
                    my $complex = Obj[Complex].new($val, :$common-obj, :$handle, :$debug);
                    @result.push: $complex;
                }
                when Hash       {
                    my Str:D      $name = $key;
                    $name ~~ s/ ^ [ $sigil ] /%/;
                    my Variable:D $frame-name = $name;
                    @result.push: self.convert-hash-to-internal-format($val, $frame-name);
                }
                when Array      {
                    @result.push: self.convert-array-to-internal-format($val);
                }
                default         {
                    @result.push: $val;
                }
            } # given $val #
        } # for @array.kv -> $key, $val #
        return @result;
    } # method convert-array-to-internal-format(::?CLASS:D: @array --> Array)  #

    method convert-to-internal-format(::?CLASS:D: %actions, Variable:D $frame-name --> Frame:D) {
        my %arg_1 = name => '%actions', value => %actions, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg_2 = name => 'self',     value => self,     place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my CommonIntermediate:D $common-obj = self;
        my IO::Handle:D         $handle     = self.get-handle;
        my Bool:D               $debug      = self.get-debug;
        my @args_ = %arg_1, %arg_2;
        self.dd-handle(|@args_) if self.get-debug;
        my %result := Frame.new( :name($frame-name), :$common-obj, :$handle, :$debug);
        #`«««################################################################
        #                                                                   #
        #                            %frame-name                            #
        #                                                                   #
        ##################################################################»»»
        if %actions<%main-frame> ~~ Hash {
            my Variable:D $name = '%main-frame';
            my %main-frame      := self.convert-hash-to-internal-format(%actions<%main-frame>, $name);
            self.symbol-table-add(%main-frame);
            %result<%main-frame> = %main-frame;
            my %arg1 = name => '%main-frame', value => %main-frame, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '%result', value => %result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg3 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg4 = name => 'self.Array', value => self.Array, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2, %arg3, %arg4;
            self.dd-handle(|@args) if self.CommonBase::get-debug;
        } else {
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: '\%main-frame should always be a Hash.");
        }
        #`«««################################################################
        #                                                                   #
        #                               %vars                               #
        #                                                                   #
        ##################################################################»»»
        if %actions<%vars> ~~ Hash {
            my Variable:D $frame-name = '%vars';
            my %vars      := self.convert-hash-to-internal-format(%actions<%vars>, $frame-name);
            %result<%vars> = %vars;
            my %arg1 = name => '%vars', value => %vars, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '%result', value => %result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2;
            self.dd-handle(|@args) if self.CommonBase::get-debug;
        } else {
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: '\%vars should always be a Hash.");
        }
        #`«««################################################################
        #                                                                   #
        #                          &before function                         #
        #                                                                   #
        ##################################################################»»»
        if (%actions<&before> ~~ Array) && (@(%actions<&before>)[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ /) {
            my @before = %actions<&before>;
            %result<&before> = Fun.new(@before, :perms(pmRX), :name('&before'));
        } else {
            my %arg1 = name => '%actions<&before>', value => %actions<&before>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '(%actions<&before>).^name', value => (%actions<&before>).^name, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args;
            @args.push:  %arg1;
            self.dd-handle(|@args) if self.get-debug;
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: `&before' should always be an Array, with first element of either "method", "cmds" or "scope".>);
        }
        #`«««################################################################
        #                                                                   #
        #                            Body paths                             #
        #                                                                   #
        ##################################################################»»»
        if (%actions<@body-paths> ~~ Array) && (%actions<@body-paths>.map( { ?($_ ~~ Hash) } ).reduce( &infix:<&&> ) ) {
            my @body-paths = %actions<@body-paths>[0];
            my %arg1 = name => '@body-paths', value => @body-paths, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args;
            @args.push:  %arg1;
            self.dd-handle(|@args);
            unless @body-paths ~~ Array {
                self.CommonBase::get-handle.say: qq<Error: \@body-paths is nolonger an Array!!!!>;
                my %arg1 = name => '@body-paths', value => @body-paths, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                my @args;
                @args.push:  %arg1;
                self.dd-handle(|@args);
            }
            my @res;
            for @body-paths.keys -> $ind {
                unless @body-paths[$ind] ~~ Hash {
                    my %arg1 = name => '$ind', value => $ind, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => '@body-paths[$ind]', value => @body-paths[$ind], place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2;
                    self.dd-handle(|@args);
                }
                my %elt = @body-paths[$ind];
                my %arg1 = name => '$ind', value => $ind, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                my %arg2 = name => '%elt', value => %elt, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                my @args = %arg1, %arg2;
                self.dd-handle(|@args);
                my Variable:D $frame-name = '%unknown';
                my %val = self.convert-hash-to-internal-format(%elt, $frame-name);
                @res.push: %val;
            }
            %result<@body-paths> = ArrayObj.new(@res, :raku-class(True), :null(False), :def("D"), :var(variable), :perms(pmRWX), :name('@body-paths'));
            my %arg3 = name => '@res', value => @res, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg4 = name => '%result<@body-paths>', value => %result<@body-paths>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args-d = %arg3, %arg4;
            self.dd-handle(|@args-d);
        } else {
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: `@body-paths' should always be an Array, of Hashes.>);
        }
        #`«««################################################################
        #                                                                   #
        #                            &body function                         #
        #                                                                   #
        ##################################################################»»»
        my %arg1 = name => '%actions<&body>', value => %actions<&body>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push: %arg1;
        self.dd-handle(|@args);
        if (%actions<&body> ~~ Array) && (@(%actions<&body>)[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ /) {
            my @body = %actions<&body>;
            unless @body ~~ Array {
                self.CommonBase::get-handle.say: qq<Error: \@body is nolonger an Array!!!!>;
                my %arg1 = name => '&body', value => @body, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                my @args;
                @args.push:  %arg1;
                self.dd-handle(|@args);
            }
            %result<&body> = Fun.new(@body, :name('&body'));
        } else {
            my $msg = q<Error: `&body' should always be an Array, with first element of either 'method', 'cmds' or 'scope'.>;
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg}");
        }
        #`«««################################################################
        #                                                                   #
        #                           &after function                         #
        #                                                                   #
        ##################################################################»»»
        my %arg2 = name => '%actions<&after>', value => %actions<&after>, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args1;
        @args1.push: %arg2;
        self.dd-handle(|@args1);
        if (%actions<&after> ~~ Array) && (@(%actions<&after>)[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ /) {
            my @after = %actions<&after>;
            unless @after ~~ Array {
                self.CommonBase::get-handle.say: qq<Error: \@after is nolonger an Array!!!!>;
                my %arg1 = name => '&after', value => @after, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                my @args;
                @args.push:  %arg1;
                self.dd-handle(|@args);
            }
            %result<&after> = Fun.new(@after, :name('&after'));
        } else {
            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): " ~ q<Error: `&after' should always be an Array, with first element of either "method", "cmds" or "scope".>);
        }
        #`«««################################################################
        #                                                                   #
        #                         All the other keys                        #
        #                                                                   #
        ##################################################################»»»
        my @keys = %actions.keys.grep( { $_ !~~ rx/ ^ [ '%vars' || '&before' || '@body-paths' || '&body' || '&after' || '%main-frame' ] $ / } );
        my %arg3 = name => '@keys', value => @keys, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args2;
        @args2.push:  %arg3;
        self.dd-handle(|@args2);
        for @keys -> $key {
            my Bool:D        $raku-class    = True;
            my Bool:D        $null          = True;
            my Definedness:D $def           = 'D';
            my VarType:D     $var           = frame-var;
            my Perms:D       $perms         = pmRWX;
            my Variable      $name          = $key;
            self.CommonBase::get-handle.say: qq<I have got here>;
            my %arg1 = name => "$key", value => %actions{$key}, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args;
            @args.push:  %arg1;
            self.dd-handle(|@args);
            given %actions{$key} {
                when Hash | Map {
                    unless $key ~~ rx/ ^ $hash-variable $ / {
                        my Str:D $msg = q<Error: a hash variable must follow the pattern rx/ ^ '%' [ $sigil ]? $id-pattern $ / >;
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{$key}'");
                    }
                    my Str:D      $name = $key;
                    $name ~~ s/ ^ [ $sigil ] /%/;
                    my Variable:D $frame-name = $name;
                    my %hash := self.convert-hash-to-internal-format(%actions{$key}, $frame-name);
                    %result{$key} = Frame.new-from-frame(%hash, :$raku-class, :$null, :$def, :$var, :$perms, :name('%hash'), :$common-obj, :$handle, :$debug);
                } # when Hash #
                when Array {
                    my @array = @(%actions{$key});
                    if @array[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ / {
                        unless $key ~~ rx/ ^ $function-variable $ / {
                            my Str:D $msg = q<Error: a function variable must follow the pattern rx ^ [ '&' [ $sigil ]? ]? $id-pattern $ / >;
                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{$key}'");
                        }
                        my @fun = Fun.new(@array, :$name);
                        %result{$key} = @fun;
                    } elsif @array.map( { $_ ~~ Hash } ).reduce(&infix:<&&>) {
                        my Str:D $name = $key;
                        $name ~~ s/ ^ [ '@' || '$' ] /%/;
                        my @res;
                        my $k = 0;
                        for @array -> %value {
                            @res.push: self.convert-hash-to-internal-format(%value, "{$name}-$k");
                            $k++;
                        }
                        %result{$key} = @res;
                    } else {
                        unless $key ~~ rx/ ^ $array-variable $ / {
                            my Str:D $msg = q<Error: an array variable must follow the pattern rx ^ '@' [ $sigil ]? $id-pattern $ / >;
                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{$key}'");
                        }
                        (temp $var) = variable;
                        %result{$key} = ArrayObj.new(@array, :$raku-class, :$null, :$def, :$var, :$perms, :$name);
                    }
                } # when Array #
                when List {
                    my @array = @(%actions{$key});
                    if @array[0] ~~ rx/ ^ [ 'method' || 'cmds' || 'scope' ] $ / {
                        unless $key ~~ rx/ ^ $function-variable $ / {
                            my Str:D $msg = q<Error: a function variable must follow the pattern rx ^ [ '&' [ $sigil ]? ]? $id-pattern $ / >;
                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{$key}'");
                        }
                        my @fun = Fun.new(@array, :$name);
                        %result{$key} = @fun;
                    } elsif @array.map( { $_ ~~ Hash } ).reduce(&infix:<&&>) {
                        my Str:D $name = $key;
                        $name ~~ s/ ^ [ '@' || '$' ] /%/;
                        my @res;
                        my $k = 0;
                        for @array -> %value {
                            @res.push: self.convert-hash-to-internal-format(%value, "{$name}-$k");
                            $k++;
                        }
                        %result{$key} = @res;
                    } else {
                        unless $key ~~ rx/ ^ $array-variable $ / {
                            my Str:D $msg = q<Error: an array variable must follow the pattern rx ^ '@' [ $sigil ]? $id-pattern $ / >;
                            self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{$key}'");
                        }
                        (temp $var) = variable;
                        %result{$key} = ArrayObj.new(@array, :$raku-class, :$null, :$def, :$var, :$perms, :$name);
                    }
                } # when List #
                default {
                    my Str:D $msg = q<Error: a Hash, Function or  an Array variable must be supplied >;
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): {$msg} you supplied \`{%actions{$key}.^name}'");
                }
            }
        }
        my %arg11 = name => '%result', value => %result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg12 = name => 'self',    value => self,    place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args_d;
        @args_d.push:  %arg11;
        self.dd-handle(|@args_d) if self.CommonBase::get-debug;
        return %result;
    } #`««« method convert-to-internal-format(::?CLASS:D: %actions --> Frame:D) »»»


    method symbol-table-add(::?CLASS:D: %frame where { %frame ~~ Frame } --> Bool:D) {
        self.push: %frame;
        return True;
    }

    method pop-symbol-table(::?CLASS:D:  --> Frame) {
        return self.pop;
    }

    method ls-l(Bool:D :$tree = False, *@args --> Bool:D) {
        my Proc $r;
        my @cmd;
        if shell 'which exa' {
            @cmd = 'exa', '-F', ($tree ?? '-laahigHb' !! '-lahigHTb'), '--color-scale', '--time-style=full-iso', '--icons=always';
            @cmd.push: @args if @args;
            self.get-handle.say: qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): {@cmd.join(' ')}.]      if self.get-debug;
        } else {
            my @cmd = 'ls', '--color=auto', '-Flaghi', '--color';
            @cmd.push: @args if @args;
            self.CommonBase::get-handle.say: qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): {@cmd.join(' ')}.]      if self.CommonBase::get-debug;
        }
        $r = run |@cmd, :out(self.CommonBase::get-handle), :err(self.get-handle) if self.CommonBase::get-debug;
        return self.get-debug && ($r.exitcode == 0);
    } #`««« method ls-l(Bool:D :$tree = False, *@args --> Bool:D)   »»»




    method die-handle(Str:D $msg --> Bool) {
        with self.get-log {
            if self.get-log ~~ rx/ ^ '/dev/null' $ / {
                self.get-handle = '/dev/tty'.IO.open: :append, :mode<rw>, :out-buffer(False);
            }
        }
        self.get-handle.say: $msg;
        X::AdHoc.from-slurpy(10, False, $msg).throw;
    }

    method null-value(Str:D $type-name is copy --> Mu:U)  {
        $type-name ~~ s:g/ [ ':D' || ':U' ] //;
        given $type-name {
            when 'Str'                    { return Str;                     }
            when 'Int'                    { return Int;                     }
            when 'Num'                    { return Num;                     }
            when 'Rat'                    { return Rat;                     }
            when 'FatRat'                 { return FatRat;                  }
            when 'Complex'                { return Complex;                 }
            when 'IntStr'                 { return IntStr;                  }
            when 'NumStr'                 { return NumStr;                  }
            when 'RatStr'                 { return RatStr;                  }
            when 'ComplexStr'             { return ComplexStr;              }
            when 'Hash'                   { return Hash;                    }
            when 'Date'                   { return Date;                    }
            when 'DateTime'               { return DateTime;                }
            when 'Duration'               { return Duration;                }
            when 'Instant'                { return Instant;                 }
            when 'IO::Path'               { return IO::Path;                }
            when 'Kernel'                 { return Kernel;                  }
            when 'Distro'                 { return Distro;                  }
            when 'VM'                     { return VM;                      }
            when 'Raku'                   { return Raku;                    }
            when 'IO::Spec'               { return IO::Spec;                }
            when 'Thread'                 { return Thread;                  }
            when 'ThreadPoolScheduler'    { return ThreadPoolScheduler;     }
            when 'Collation'              { return Collation;               }
            when 'Bool'                   { return Bool;                    }
            when 'Array'                  { return Array;                   }
            when 'Collation'              { return Collation;               }
            when 'Regex'                  { return Regex;                   }
            when 'Distribution::Path'     { return Distribution::Path;      }
            when 'Distribution::Hash'     { return Distribution::Hash;      }
            when 'Distribution::Resource' { return Distribution::Resource;  }
            when 'Encoding::Registry'     { return Encoding::Registry;      }
            when 'Whatever'               { return Whatever;                }
            when 'Unknown'                { return  Unknown;                }
            when 'Any'                    { return Any;                     }
            default                       { return Any;                     }
        }
        # TODO: finish this #
        #`«««
        my expr-to-type('Array[Hash[Str]]') @a;
        return @a.^type;
        #»»»
    } # method null-value(Str:D $type-name is copy, Bool :self.get-debug = get-debug() --> Mu:U)  #

    method lookup-class(::?CLASS:D: Identifier:D $name --> Klass) {
        my $result = Klass[Unknown].new(:var(class-not-found), :name('&&' ~ $name));
        given '&&' ~ $name {
            when 'IntStr'                 { $result = Klass[IntStr].new(:name('&&' ~ $name)); }
            when 'RatStr'                 { $result = Klass[RatStr].new(:name('&&' ~ $name)); }
            when 'NumStr'                 { $result = Klass[NumStr].new(:name('&&' ~ $name)); }
            when 'ComplexStr'             { $result = Klass[ComplexStr].new(:name('&&' ~ $name)); }
            when 'Str'                    { $result = Klass[Str].new(:name('&&' ~ $name)); }
            when 'Int'                    { $result = Klass[Int].new(:name('&&' ~ $name)); }
            when 'Rat'                    { $result = Klass[Rat].new(:name('&&' ~ $name)); }
            when 'FatRat'                 { $result = Klass[FatRat].new(:name('&&' ~ $name)); }
            when 'Num'                    { $result = Klass[Num].new(:name('&&' ~ $name)); }
            when 'Complex'                { $result = Klass[Complex].new(:name('&&' ~ $name)); }
            when 'Date'                   { $result = Klass[Date].new(:name('&&' ~ $name)); }
            when 'DateTime'               { $result = Klass[DateTime].new(:name('&&' ~ $name)); }
            when 'Duration'               { $result = Klass[Duration].new(:name('&&' ~ $name)); }
            when 'Instant'                { $result = Klass[Instant].new(:name('&&' ~ $name)); }
            when 'IO::Path'               { $result = Klass[IO::Path].new(:name('&&' ~ $name)); }
            when 'Kernel'                 { $result = Klass[Kernel].new(:name('&&' ~ $name)); }
            when 'Distro'                 { $result = Klass[Distro].new(:name('&&' ~ $name)); }
            when 'VM'                     { $result = Klass[VM].new(:name('&&' ~ $name)); }
            when 'Raku'                   { $result = Klass[Raku].new(:name('&&' ~ $name)); }
            when 'IO::Spec'               { $result = Klass[IO::Spec].new(:name('&&' ~ $name)); }
            when 'Thread'                 { $result = Klass[Thread].new(:name('&&' ~ $name)); }
            when 'ThreadPoolScheduler'    { $result = Klass[ThreadPoolScheduler].new(:name('&&' ~ $name)); }
            when 'Collation'              { $result = Klass[Collation].new(:name('&&' ~ $name)); }
            when 'Regex'                  { $result = Klass[Regex].new(:name('&&' ~ $name)); }
            when 'Distribution::Path'     { $result = Klass[Distribution::Path].new(:name('&&' ~ $name)); }
            when 'Distribution::Hash'     { $result = Klass[Distribution::Hash].new(:name('&&' ~ $name)); }
            when 'Distribution::Resource' { $result = Klass[Distribution::Resource].new(:name('&&' ~ $name)); }
            when 'Hash'                   { $result = Klass[Hash].new(:name('&&' ~ $name)); }
            when 'Map'                    { $result = Klass[Map].new(:name('&&' ~ $name)); }
            when 'Array'                  { $result = Klass[Array].new(:name('&&' ~ $name)); }
            when 'List'                   { $result = Klass[List].new(:name('&&' ~ $name)); }
            when 'Encoding::Registry'     { $result = Klass[Encoding::Registry].new(:name('&&' ~ $name)); }
            when 'Capture'                { $result = Klass[Capture].new(:name('&&' ~ $name)); }
            when 'NFC'                    { $result = Klass[NFC].new(:name('&&' ~ $name)); }
            when 'NFD'                    { $result = Klass[NFD].new(:name('&&' ~ $name)); }
            when 'NFKC'                   { $result = Klass[NFKC].new(:name('&&' ~ $name)); }
            when 'NFKD'                   { $result = Klass[NFKD].new(:name('&&' ~ $name)); }
            when 'Whatever'               { $result = Klass[Whatever].new(:name('&&' ~ $name)); }
            when 'Any'                    { $result = Klass[Any].new(:name('&&' ~ $name)); }
            when 'Mu'                     { $result = Klass[Mu].new(:name('&&' ~ $name)); }
            default {
                #`«««#######################################################################
                #                                                                          #
                #   The following assumes I will eventually impliment user defined types   #
                #                                                                          #
                #########################################################################»»»
                for self.SymbolTable::reverse()  -> %sym {
                    if %sym{'&&' ~ $name}:exists {
                        $result = %sym{'&&' ~ $name};
                        unless $result ~~ Klass {
                            self.die-handle(qq<Error: class is not of type Klass: you got {$result.^name}, The SymbolTable is corupted!!!>);
                        }
                        last;
                    }
                } # for @symbol-table.reverse()  -> %sym #
            } # default #
        } # given $name #
        return $result;
    } # method lookup-class(::?CLASS:D: Identifier:D $name --> Klass) #

    method def-class(::?CLASS:D: Identifier:D $name, Klass:D $klass --> Bool:D) {
        self.SymbolTable[0]{'&&' ~ $name} = $klass;
    }

    method lookup-define(::?CLASS:D: ::T $value, Bool:D :$raku-class = True --> Klass) {
        my Str:D $type-name = T.^name;
        my $type = T;
        my Definedness:D $def = '';
        if $type-name ~~ rx/ ^ $<type> = [ $id-pattern ] [ ':' $<def> = [ 'D' || 'U' ] ]? $/ {
            $type-name = ~$<type>;
            my Str $definedness = ~$<def>;
            $def  = $def with $definedness;
        }
        my $klass = self.lookup-class($type-name);
        my $result;
        if $klass.var ~~ class-not-found {
            $result = Klass[T].new($value, :$raku-class, :null(True), :def('U'), :var(class-def), :perms(pmRead),
                                            :name('&&' ~ $type-name), :self.get-handle, :self.get-debug);
            self.def-class($type-name, $result);
        } else {
            $result = $klass;
        }
        return $result;
    }


    method my-variable(::?CLASS:D: Variable:D $name, ::T $value, Str:D :$type-name is copy = T.^name, VarType:D :$var is copy = variable,
                                                                    Perms:D :$perms = pmRW, Bool:D :$raku-class is copy = True --> Bool:D) {
        my TypeSpecDefinedness:D ($type, $null, $definedness) = self.get-type-name($value);
        if $type ~~ rx/ ^ $<type> = [ $id-pattern ] [ ':' $<def> = [ 'D' || 'U' ] ]? $/ {
            $type = ~$<type>;
            my Str $def = ~$<def>;
            $definedness  = $def with $def;
        }
        my $klass = self.lookup-class($type);
        my Definedness:D $var-def  = '';
        my Bool:D        $var-null = True;
        my Identifier:D  $var-type = '';
        if $klass.var ~~ class-not-found {
            return False; # TODO: fix this it is half done #
        } elsif $type-name ~~ rx/ ^ $<type> = [ $id-pattern ] [ ':' $<def> = [ 'D' || 'U' ] ]? $ / {
            $raku-class = $klass.raku-class;
            $var-def  = ~$<def> with ~$<def>;
            $var-null = (($var-def eq 'U') ?? True !! False);
            $var-type = ~$<type>;
        }
        unless [ $type, $null,  $definedness ] defEqv [ $var-type, $var-null,  $var-def ] {
            self.die-handle(qq<Error: cannot assign value of type {$value.^name} to a variable of type $type({($var-def eq '' ?? '' !! ':' ~ $var-def)})>);
        }
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D  $handle     = self.get-handle;
        my Bool:D        $debug      = self.get-debug;
        my $obj = mkObj($value, :$raku-class, :null($var-null), :def($var-def), :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);

        self.SymbolTable::[*-1]{$name} = $obj;
        return True;
    }

    method our-variable(Variable:D $name, ::T $value, Str:D :$type-name is copy = $value.^name, VarType:D :$var is copy = variable,
                            Perms:D :$perms = pmRW, Bool:D :$raku-class is copy = True --> Bool:D) {
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D  $handle     = self.get-handle;
        my Bool:D        $debug      = self.get-debug;
        my TypeSpecDefinedness:D ($type, $null, $definedness) = self.get-type-name($value);
        if $type ~~ rx/ ^ $<type> = [ $id-pattern ] [ ':' $<def> = [ 'D' || 'U' ] ]? $/ {
            $type = ~$<type>;
            my Str $def = ~$<def>;
            $definedness  = $def with $def;
        }
        my $klass = self.lookup-class($type);
        my Definedness:D $var-def  = '';
        my Bool:D        $var-null = True;
        my Identifier:D  $var-type = '';
        if $klass.var ~~ class-not-found {
            return False; # TODO: fix this it is half done #
        } elsif $type-name ~~ rx/ ^ $<type> = [ $id-pattern ] [ ':' $<def> = [ 'D' || 'U' ] ]? $ / {
            $raku-class = $klass.raku-class;
            $var-def  = ~$<def> with ~$<def>;
            $var-null = (($var-def eq 'U') ?? True !! False);
            $var-type = ~$<type>;
        }
        unless [ $type, $null,  $definedness ] defEqv [ $var-type, $var-null,  $var-def ] {
            self.die-handle(qq<Error: cannot assign value of type {$value.^name} to a variable of type $type({($var-def eq '' ?? '' !! ':' ~ $var-def)})>);
        }
        my $obj = mkObj($value, :$raku-class, :null($var-null), :def($var-def), :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);

        self.SymbolTable::[0]{$name} = $obj;
        return True;
    }

    method get-value(::?CLASS:D: Variable:D $name)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: may even not be a symbol.>) if $obj.var == unknown-var;
        return $obj.value;
    }

    method get-var(::?CLASS:D: Variable:D $name --> VarType:D)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: may even not be a symbol.>) if $obj.var == unknown-var;
        return $obj.var;
    }

    method get-raku-class(::?CLASS:D: Variable:D $name --> Bool:D)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: Unkown variable.>) if $obj.var == unknown-var;
        return $obj.raku-class;
    }

    method get-perms(::?CLASS:D: Variable:D $name --> Str:D)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: may even not be a symbol.>) if $obj.var == unknown-var;
        return $obj.perms;
    }

    method get-type(::?CLASS:D: Variable:D $name --> Str:D)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: may even not be a symbol.>) if $obj.var == unknown-var;
        return $obj.type;
    }

    method get-definedness(::?CLASS:D: Variable:D $name --> Str:D)  {
        my $obj = self.resolve-symbol($name);
        self.die-handle(qq<Error: may even not be a symbol.>) if $obj.var == unknown-var;
        return $obj.def;
    }

    method let-variable(::?CLASS:D: Variable:D $name,
                        ::T :$value is copy = self.get-value($name),
                        Str:D :$type-name is copy = self.get-type($name),
                        VarType:D :$var is copy = self.get-var($name),
                        Perms:D :$perms = self.get-perms($name),
                        Bool:D :$raku-class is copy = self.get-raku-class($name),
                        Str:D :$def = self.get-definedness($name) --> Bool:D) {
        if $var ~~ unknown-var {
            return False;
        }
        my Bool:D $null = True;
        $null = False with $value;
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D  $handle     = self.get-handle;
        my Bool:D        $debug      = self.get-debug;

        my $obj = mkObj($value, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);

        self.SymbolTable::[*-1]{$name} = $obj;
        return True;
    }

    method resolve-symbol(::?CLASS:D: Variable:D $name --> Obj)  {
        my $result;
        my %arg__1 = name => '$name', value => $name, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg__2 = name => 'self.Str',  value => self.Str,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @arg__s = %arg__1, %arg__2;
        self.dd-handle(|@arg__s) if self.get-debug;
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D  $handle     = self.get-handle;
        my Bool:D        $debug      = self.get-debug;
        for self.reverse()  -> %sym_ {
            my %sym  = %(%sym_).Hash;
            $result  = %sym{$name} if %sym{$name}:exists;
            my %arg1 = name => '%sym_', value => %sym_, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '%sym', value => %sym, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg3 = name => '$result', value => $result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2, %arg3;
            self.dd-handle(|@args) if $debug;
            last if $result;
        }
        my %arg1 = name => '$result', value => $result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        self.dd-handle(|@args) if $debug;
        my Bool:D        $raku-class = True;
        my Bool:D        $null       = False;
        my Definedness:D $def        = 'D';
        my VarType:D     $var        = system-var;
        my Perms:D       $perms      = pmRead;
        unless $result {
            given $name {
                when '$log'                 {
                    (temp    $var)  = const-var;
                    my Str:D $value = self.CommonBase::get-log;
                    $result = Obj[Str].new($value,      :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);          
                }
                when '$debug'               {
                    (temp     $var)  = const-var;
                    my Bool:D $debug = self.CommonBase::get-debug;
                    $result = Obj[Bool].new($debug,     :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);        
               }
                when '$HOME'|'$*HOME'       {
                    $result = Obj[IO::Path].new($*HOME, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);           
                }
                when '%*ENV'                {
                    $result = Obj[Hash].new(%*ENV,      :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);            
                }
                when '$*INIT-INSTANT'       {
                    my Instant $val = $*INIT-INSTANT;
                    my Str:D $name = '$*INIT-INSTANT';
                    $result = Obj[Instant].new($val,    :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);   
                }
                when '$*TZ'                 {
                    $result = Obj[Int].new($*TZ,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);             
                }
                when '$*CWD'                {
                    my $CWD = $*CWD;
                    $result = Obj[IO::Path].new($CWD,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);            
                }
                when '$*KERNEL'             {
                    my Kernel $val = $*KERNEL;
                    $result = Obj[Kernel].new($val,     :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);         
                }
                when '$*DISTRO'             {
                    my Distro $val = $*DISTRO;
                    $result = Obj[Distro].new($val,     :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);         
                }
                when '$*VM'                 {
                    $result = Obj[VM].new($*VM,         :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);             
                }
                when '$*RAKU'               {
                    my Raku $val = $*RAKU;
                    $result = Obj[Raku].new($val,       :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);           
                }
                when '$*PID'                {
                    $result = Obj[Int].new($*PID,       :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);            
                }
                when '$*PROGRAM-NAME'       {
                    my Str:D $val = $*PROGRAM-NAME;
                    my Str:D $name = '$*PROGRAM-NAME';
                    $result = Obj[Str].new($val,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);   
                }
                when '$*PROGRAM'            {
                    my IO::Path:D $val = $*PROGRAM;
                    $result = Obj[IO::Path].new($val,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*EXECUTABLE-NAME'    {
                    my Str:D  $val = $*EXECUTABLE-NAME;
                    my Str:D $name = '$*EXECUTABLE-NAME';
                    $result = Obj[Str].new($val,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*EXECUTABLE'         {
                    my IO::Path:D $val  = $*EXECUTABLE;
                    my Str:D      $name = '$*EXECUTABLE';
                    $result = Obj[IO::Path].new($val,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*USER'               {
                    $result = Obj[IntStr].new($*USER,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*GROUP'              {
                    my IntStr:D $val = $*GROUP;
                    $result = Obj[IntStr].new($val,     :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*SPEC'               {
                    my IO::Spec $val = $*SPEC;
                    $result = Obj[IO::Spec].new($val,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*TMPDIR'             {
                    my IO::Path $val = $*TMPDIR;
                    $result = Obj[IO::Path].new($val,   :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*DEFAULT-READ-ELEMS' {
                    my Int $val = $*DEFAULT-READ-ELEMS;
                    my Str:D $name = '$*TMPDIR';
                    (temp $perms) = pmRW;
                    $result = Obj[Int].new($val,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*COLLATION'           {
                    my Collation $val = $*COLLATION;
                    (temp $perms) = pmRW;
                    my Str:D     $name = '$*COLLATION';
                    $result = Obj[Collation].new($val,  :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*RAT-OVERFLOW'       {
                    my Num   $val  = $*RAT-OVERFLOW;
                    (temp $perms)  = pmRW;
                    my Str:D $name = '$*RAT-OVERFLOW';
                    $result = Obj[Num].new($val,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                when '$*TOLERANCE'          {
                    my Num   $val  = $*TOLERANCE;
                    (temp $perms)  = pmRW;
                    my Str:D $name = '$*TOLERANCE';
                    $result = Obj[Num].new($val,        :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
                }
                default                     {
                    my %arg1 = name => 'self.Str',  value => self.Str,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my %arg2 = name => '$name', value => $name, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
                    my @args = %arg1, %arg2;
                    self.dd-handle(|@args) if $debug;
                    my Unknown:D $val         = Unknown.new;
                    (temp        $raku-class) = False;
                    (temp        $null)       = True;
                    (temp        $def)        = 'U';
                    (temp        $var)        = unknown-var;
                    $result = Obj[Unknown].new($val,    :$raku-class, :$null, :$def, :$var, :$perms, :name('$unknown'), :$common-obj, :$handle, :$debug);
                }
            }
        }
        my %arg3 = name => '$result', value => $result, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg4 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @arg_s = %arg3, %arg4;
        self.dd-handle(|@arg_s) if $debug;
        return $result;
    } # method resolve-symbol(::?CLASS:D: Variable:D $name --> Obj) #

    method dd-like(::?CLASS:D: Bool:D :$file-line = True, *@var-names --> Bool:D) {
        self.CommonBase::get-handle.print: "$?FILE\[$?LINE\] ({&?ROUTINE.name}): " if $file-line;
        for @var-names -> $name {
            my $spec = self.resolve-symbol($name);
            my Str:D $def = $spec.def ?? ':' ~ $spec.def !! '';
            self.CommonBase::get-handle.say: "{$spec.type-name}{$def} $name == {$spec.value}";
        }
        return True;
    }

    method dd-handle(::?CLASS:D: Bool:D :$file-line = True, Bool:D :$double-space = True, *@var-names --> Bool:D) {
        self.get-handle.print: "$?FILE\[$?LINE\] ({&?ROUTINE.name}): " if $file-line;
        for @var-names -> %spec {
            my $place  = %spec<place> // 'place-unkown';
            my $name   = %spec<name> // 'name-unkown';
            my $value  = %spec<value> // 'value-unkown';
            my $type   = $value.^name;
            self.get-handle.say() if $double-space;
            self.get-handle.say: "{$place}: {$type} $name == {$value.raku}";
            self.get-handle.say() if $double-space;
        }
    }

    method access-array(::?CLASS:D: @array, Str:D $access-spec  --> Array) {
        my Regex $qualify-access = rx/ [ [ [ '.' || ':' ] \w+ [ [ '-' ]? \w+ ]* ]* || '[' \s* \d \s* ']' ]* /;
        if $access-spec ~~ rx/ ^ $<head> = [ [ '.' || ':' ] [ \w+ [ [ '-' ]? \w+ ]* ]* ] $<tail> = [ [ $qualify-access ]? ] $ / {
            my Str:D $head = ~($<head>) // '';
            my Str:D $tail = ~($<tail>) // '';
            if $head ne '' {
                given $head {
                    when '.kv' {
                        return @array.kv if $tail eq '';
                        return self.access-array(@array.kv, $tail);
                    }
                    when '.flat' {
                        return @array.flat if $tail eq '';
                        return self.access-array(@array.flat, $tail);
                    }
                    when '.List' {
                        return @array.List if $tail eq '';
                        return self.access-array(@array.List, $tail);
                    }
                    when '.Slip' {
                        return @array.Slip if $tail eq '';
                        return self.access-array(@array.Slip, $tail);
                    }
                    default { return @array; }
                }
            } else {
                return @array;
            }
        }  else {
            return @array;
        }
    } # method access-array(@array, Str:D $access-spec, Bool:D --> Array)  #

    method prefix:<issym>(Variable:D $variable)  {
        return self.isSymbol($variable);
    }

    method isSymbol(Variable:D $variable --> Bool:D) {
        my $obj = self.resolve-symbol($variable);
        return $obj.value !=== Unknown && $obj.var  !~~ unknown-var && $obj.type !~~ Unknown;
    }

    multi method isBoolSymbol(Variable:D $var --> Bool:D) {
        my $obj = self.resolve-symbol($var);
        return $obj.value ~~ Bool && $obj.type ~~ Bool;
    }

    multi method prefix:<bool>(Variable:D $var --> Bool:D) {
        return self.isBoolSymbol($var);
    }

    multi method isBoolSymbol($obj where { $obj ~~ Obj[Bool] } --> Bool:D)  {
        return $obj.value ~~ Bool && $obj.type ~~ Bool;
    }

    multi method prefix:<bool>($obj where { $obj ~~ Obj[Bool] } --> Bool:D)  {
        return self.isBoolSymbol($obj);
    }

    method parse-string(Str:D $str-lit is copy, UInt :$count is copy = 0, Str:D :$opening-quote = '"',
                                                                       Str:D :$closing-quote = '"',
                                                                       Bool :$interpretable = True,
                                                                       ErrorAction:D :$action = ignoreError --> Str:D)  {
        $count++;
        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: parse-string() recursion too deep \$count: $count exceeds \$parse-max: {self.CommonBase::get-parse-max}") if $count > self.CommonBase::get-parse-max;
        my Str:D $result = '';
        my $begin-brace = '{';
        my $end-brace   = '}';
        my Str:D $pattern0-str = qq[ <-[\$\\$begin-brace]> ];
        my Regex $pattern0     = rx/ <$pattern0-str> /;
        my Str:D $pattern1-str = qq[ <[\$\\$begin-brace]> ];
        my Regex $pattern1     = rx/ <$pattern1-str> /;
        while $str-lit ~~ rx/ ^ $<start> = [ [ $pattern0 ]* ] [ $<bs> = [ $pattern1 ] $<next> = [ . ] ]? $<tail> = [ .* ] $ / {
            with ~$<start> {
                $result ~= ~$<start>;
            }
            with ~$<tail> {
                $str-lit = ~$<tail>;
            } else {
                $str-lit = '';
            }
            with ~$<bs> {
                given ~$<bs> {
                    when '\\' {
                        with ~$<next> {
                            given ~$<next> {
                                when '0' { $result            ~= "\0"; }
                                when 'a' { $result            ~= "\a"; }
                                when 'b' { $result            ~= "\b"; }
                                when 'e' { $result            ~= "\e"; }
                                when 'f' { $result            ~= "\f"; }
                                when 'n' { $result            ~= "\n"; }
                                when 'r' { $result            ~= "\r"; }
                                when 't' { $result            ~= "\t"; }
                                when '$' { $result            ~= '$'; }
                                when rx/ <[\{\[\(\<«»\>\)\]\}]> / { $result ~= ~$<next>; }
                                when $opening-quote { $result ~= $opening-quote; }
                                when $closing-quote { $result ~= $closing-quote; }
                                default { $result             ~= ~$<next>; }
                            } # given ~$<next> #
                        } # with ~$<next> #
                    } # when '\\' #
                    when '$' {
                        if $interpretable {
                            my $tmp = ~$<next> ~ $str-lit;
                            if $tmp ~~ rx/ ^ $<var> = [ [ $twigil ]? $id-pattern ] $<rest> = [ .* ] $ / {
                                my Str:D $var  = '$' ~ ~$<var>;
                                my %spec = self.resolve-symbol($var);
                                unless %spec«null» {
                                    if %spec«type-name» eq 'Str' {
                                        $result ~= self.parse-string(%spec«value», :$count, :$opening-quote, :$closing-quote, :$interpretable);
                                    } else {
                                        $result ~= %spec«value».Str;
                                    }
                                }
                                with ~$<rest> {
                                    $str-lit = ~$<rest>;
                                } else {
                                    $str-lit = '';
                                }
                            } else {
                                my $var = '$' ~ ~$<next>;
                                my %spec = self.resolve-symbol($var);
                                unless %spec«null» {
                                    if %spec«type-name» eq 'Str' {
                                        $result ~= self.parse-string(%spec«value», :$count, :$opening-quote, :$closing-quote, :$interpretable);
                                    } else {
                                        $result ~= %spec«value».Str;
                                    }
                                }
                                given $action {
                                    when ignoreError { #`«$result ~= '$' ~ ~$<next>;» }
                                    when leaveVar    { $result ~= '$' ~ ~$<next>; }
                                    when throwExcept {
                                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: variable \`$var' not found.]);
                                    }
                                }
                            }
                        } else {
                            $result ~= '$';
                            with ~$<next> {
                                $str-lit = ~$<next> ~ $str-lit;
                            }
                        }
                    }
                    when $begin-brace #`« now look for an unquoted '$end-brace' » {
                        my $tmp = ~$<next> ~ $str-lit;
                        if $interpretable {
                            if $tmp ~~ rx/ ^ $<expr> = [ .*  ] <!before [ [ '\\\\' ]* '\\' ] > $begin-brace $<rest> = [ .* ] $ / {
                                my Str:D $expr = ~$<expr> // '';
                                my Str   $rest = ~$<rest>;
                                $result ~= self.eval-expr($expr);
                                $str-lit = $rest with $rest;
                            } else {
                                given $action {
                                    when ignoreError {
                                        $result ~= self.eval-expr($tmp);
                                        $str-lit = '';
                                        last;
                                    }
                                    when leaveVar    {
                                        $result ~= $tmp;
                                        $str-lit = '';
                                        last;
                                    }
                                    when throwExcept {
                                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): unclosed \`{~$<bs>}'!");
                                    }
                                } # given $action #
                            } # if $tmp ~~ rx/ ^ $<expr> = [ .*  ] <!before [ [ '\\\\' ]* '\\' ] > $begin-brace $<rest> = [ .* ] $ / ... else ... #
                        } else { # if $interpretable #
                            $result ~= '{';
                            if ~$<next> eq '}' {
                                $result ~= ~$<next>;
                            } else {
                                $str-lit = $tmp;
                            }
                        } # if $interpretable #
                    } #`««« when $begin-brace #`« now look for an unquoted '$end-brace' » »»»
                } # given ~$<bs> #
            } # with ~$<bs> #
        } #`««« while $str-lit ~~ rx/ ^ $<start> = [ <-[\\\${]>* ] [ $<bs> = [ '\\\${' ] $<next> = [ .? ] $<tail> = [ .* ] ]? $ /
                                                                             #`« look for '\' '}' or '$' lack of a closing '}' is an error » »»»
        return $result;
    } #`««« method parse-string(::?CLASS:D: Str:D $str-lit is copy, UInt :$count is copy = 0, Str:D :$opening-quote = '"',
                                                                       Str:D :$closing-quote = '"',
                                                                       Bool :$interpretable = True,
                                                                       rrorAction:D :$action --> Str:D)  »»»

    method cmds(::?CLASS:D: IO::Handle:D $handle, Bool:D :$debug = False, *@rest --> Bool:D) {
    }

    method scope(::?CLASS:D: %frame, *@rest --> Bool:D) {
        my Bool:D $result = False;
        my CommonIntermediate:D   $common-obj = self;
        my IO::Handle:D  $handle     = self.get-handle;
        my Bool:D        $debug      = self.get-debug;
        my Proc $r;
        self.symbol-table-add(Frame.new-from-frame(%frame, :$common-obj, :$handle, :$debug)); 
        for @rest -> @cmd is copy {
            my Str:D $first = @cmd.shift;
            given $first {
                when 'for' {
                    my Str $identifier;
                    my Str $rest;
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: \`for' expected arguments got nothing") unless @cmd.tail(*-1);
                    my Str $arg = @cmd.shift;
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: invalid argument {$arg.raku} to \`for'.") without $arg;
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: invalid argument empty string or blank spaces supplied as argument to \`for'.") if $arg.trim eq '';
                    self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: invalid argument to \`for' expected \`Str' ref to Array got {$arg.raku} of type \`{$arg.^name}'.")
                                                                                                                                            unless $arg.does(Stringy);
                    $arg = self.resolve($handle, $arg, :$debug);
                    if $arg.does(Str) {
                        given $arg {
                            when rx/ ^ $<identifier> = [ '@' [ $twigil ]? $id-pattern ] $<access-spec> = [ $qualify-access ] $ / {
                                $identifier  = ~($<identifier>)         // Str;
                                my Str $access-spec = ~($<access-spec>) // Str;
                                my %spec     = self.resolve-symbol($identifier);
                                my @value;
                                if %spec«null» {
                                    $result &&= False;
                                    self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: for called on a null symbol]);
                                } else {
                                    given %spec«type-name» {
                                        when rx/ ^ $<type> = [ [ $type-pattern ]? ] \s+ 'Array' $<type2> = [ [ '[' $type-pattern ']' ]? ] $ / {
                                            my @res = |@(%spec«value»);
                                            my $peek = @cmd[0];
                                            @cmd.shift if $peek eq '->'; # skip punct #
                                            my $place-holder = @cmd.pop;
                                            my @args = self.access-array($handle, :$debug, @res, $access-spec);
                                            for @args -> %arg {
                                                self.symbol-table-add(Frame.new-from-hash({ $place-holder => %arg }, :$common-obj, :$handle, :$debug)); 
                                                if self.scope($handle, %arg, :$debug, |@cmd) {
                                                    $handle.say: "$?FILE\[$?LINE\] ({&?ROUTINE.name}): for loop succeeded" if $debug;
                                                    $result &&= True;
                                                } else {
                                                    $handle.say: "$?FILE\[$?LINE\] ({&?ROUTINE.name}): for loop failed" if $debug;
                                                    $result &&= False;
                                                }
                                                self.pop-symbol-table; # pop { $place-holder => %arg } #
                                            } # for @args -> %arg #
                                        } # when rx/ ^ $<type> = [ [ $type-pattern ]? ] \s+ 'Array' $<type2> = [ [ '[' $type-pattern ']' ]? ] $ / #
                                    } # given %spec«type-name» #
                                } # if %spec«null» ... else ... #
                            } # when rx/ ^ $<identifier> = [ '@' [ $twigil ]? $id-pattern ] $<access-spec> = [ $qualify-access ] $ / #
                            default {
                                self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Syntax error: for should be followed by an array,  found: \`$arg'");
                            }
                        } # given $arg #
                    } elsif $arg.does(List) {
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: 'for' expects an array ref you supplied an array of commands.");
                    } else { # if $arg.does(Str) #
                        self.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: 'for' expects an array got {$arg.^name}");
                    } # if $arg.does(Str) ... else ... #
                    $result &&= True;
                } # when 'for' #
                when 'cd'|'chdir' {
                    my Str $identifier;
                    my Str:D $arg = @cmd.shift;
                    given $arg {
                        when rx/ ^ $<identifier> = [ [ '$' [ $twigil ]? $id-pattern ]? ] $ / {
                            $identifier = ~($<identifier>) // Str;
                            with $identifier {
                                my %spec    = self.resolve-symbol($identifier);
                                my Str:D $value = '';
                                if %spec«null» {
                                    self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: for called on a null symbol]);
                                } else {
                                    $value = self.resolve($handle, %spec«value», :$debug);
                                    $result &&= $value.IO.chdir.Bool;
                                    $handle.print("$?FILE\[$?LINE\] ({&?ROUTINE.name}): pwd == ") if $debug; run('pwd', :out($handle), :err($handle)) if $debug; $handle.say('') if $debug;
                                }
                            }
                        }
                    }
                } # when 'cd'|'chdir' #
                when 'mkdir' {
                    my Str $identifier;
                    my Str:D $arg = @cmd.shift;
                    given $arg {
                        when rx/ ^ $<identifier> = [ [ '$' [ $twigil ]? $id-pattern ]? ] $ / {
                            $identifier = ~($<identifier>) // Str;
                            with $identifier {
                                my %spec    = self.resolve-symbol($identifier);
                                my Str:D $value = '';
                                if %spec«null» {
                                    self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: for called on a null symbol]);
                                } else {
                                    $value = self.resolve($handle, %spec«value», :$debug);
                                    $result &&= $value.IO.mkdir.Bool;
                                    $handle.print("$?FILE\[$?LINE\] ({&?ROUTINE.name}): pwd == ") if $debug; run('pwd', :out($handle), :err($handle)) if $debug; $handle.say('') if $debug;
                                }
                            }
                        }
                        when rx/ ^ $path-pattern $ / {
                            $result &&= $arg.IO.mkdir.Bool;
                        }
                        default { 
                            $handle.say: "Error: bad value for path, expected path or scalar, got \`$arg'.";
                            self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: bad value for path, expected path or scalar, got \`$arg'.]);
                        }
                    }
                } # when $first ~~ 'mkdir' #
                when 'debug' {
                    $result &&= self.cmds($handle, :$debug, |@cmd) if $debug;
                } # when 'debug' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        $r = run('pwd', :out($handle), :err($handle));
                    } else {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    }
                } # when 'pwd' #
                when 'rmtree' {
                    my Str $identifier;
                    my Str:D $arg = @cmd.shift;
                    given $arg {
                        when rx/ ^ $<identifier> = [ [ '$' [ $twigil ]? $id-pattern ]? ] $ / {
                            $identifier = ~($<identifier>) // Str;
                            with $identifier {
                                my %spec    = self.resolve-symbol($identifier);
                                my Str:D $value = '';
                                if %spec«null» {
                                    self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: for called on a null symbol]);
                                } else {
                                    $value = self.resolve($handle, %spec«value», :$debug);
                                    $result &&= $value.IO.mkdir.Bool;
                                    $handle.print("$?FILE\[$?LINE\] ({&?ROUTINE.name}): pwd == ") if $debug; run('pwd', :out($handle), :err($handle)) if $debug; $handle.say('') if $debug;
                                }
                            }
                        }
                    }
                } # when 'rmtree' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    } else {
                        $r = run('pwd', :out($handle), :err($handle));
                    }
                } # when $first ~~ 'cd' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        $r = run('pwd', :out($handle), :err($handle));
                    } else {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    }
                } # when $first ~~ 'cd' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        $r = run('pwd', :out($handle), :err($handle));
                    } else {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    }
                } # when $first ~~ 'cd' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        $r = run('pwd', :out($handle), :err($handle));
                    } else {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    }
                } # when $first ~~ 'cd' #
                when 'pwd' {
                    my Str $identifier;
                    if @cmd {
                        $r = run('pwd', :out($handle), :err($handle));
                    } else {
                        self.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): Error: extra arguments for pwd expected 0 got {+@cmd}]);
                    }
                } # when $first ~~ 'cd' #
                # TODO: finish this #
            } # given $first #
        } # for @rest -> @cmd is copy #
        self.pop-symbol-table; # remove %frame #
        return $result;
    } # method scope(::?CLASS:D: %frame, *@rest --> Bool:D) #
} # class CommonObj is SymbolTable does CommonBase is export #
