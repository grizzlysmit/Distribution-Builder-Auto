use v6.d;
unit module Gzz::Auto::Actual::Grammar:ver<0.0.1>:auth<Francis Grizzly Smit (grizzly@smit.id.au)>;
use Gzz::Auto::Common;

INIT my Bool:D $debug-grammar = False;

####################################
#                                  #
#  To turn On or Off debugging     #
#  Comment or Uncomment this       #
#  following line.                 #
#                                  #
####################################
#INIT use Grammar::Debugger; $debug-grammar = True;
#INIT $debug-grammar = True;
#use Grammar::Tracer;


#`«««##################################################################################################
#                                                                                                     #
#                                                                                                     #
#      Only call this from it's parent class (i.e. Gzz::Auto::Grammar), as it will form a closure,    #
#      and we only need one of them as they are effectively an object instance.                       #
#                                                                                                     #
#                                                                                                     #
#                                                                                                     #
####################################################################################################»»»

my Bool:D       $debug          = False;

my IO::Handle:D $handle         = '/dev/tty'.IO.open: :append, :mode<rw>, :out-buffer(False);

$handle.say: "Grammar::Debugger is on" if $debug-grammar;

my GrammarBase    $grammar-base = GrammarBase;


my CommonIntermediate:D    $common-obj     = CommonIntermediate.new;

sub init-actual-grammar(Bool:D $debug-i, IO::Handle:D $handle-i, CommonObj:D $common-obj-i, GrammarBase:D $grammar-base-i  --> Bool:D ) is export {
    $debug        = $debug-i;
    $handle       = $handle-i;
    $common-obj   = $common-obj-i;
    $grammar-base = $grammar-base-i;
    return True;
}


#`«««##########################################################################################
#                                                                                             #
#                                                                                             #
#                                                                                             #
#                                The Body of the Module/Closure                               #
#                                                                                             #
#                                                                                             #
#                                                                                             #
############################################################################################»»»





sub dd-handle(Bool:D :$file-line = True, Bool:D :$double-space = True, *@var-names --> Bool:D) {
    $handle.print: "$?FILE\[$?LINE\] " if $file-line;
    for @var-names -> %spec {
        my $place  = %spec<place> // 'place-unkown';
        my $name   = %spec<name> // 'name-unkown';
        my $value  = %spec<value> // 'value-unkown';
        my $type   = $value.^name;
        $handle.say() if $double-space;
        $handle.say: "{$place}: {$type} $name == {$value.raku}";
        $handle.say() if $double-space;
    }
}

my   Bool:D        $raku-class = True;
my Bool:D        $null       = False;
my VarType:D     $var        = variable;
my Perms:D       $perms      = pmRead;
my Definedness:D $def        = 'D';

sub die-handle(Str:D $msg --> Bool) {
    $handle.say: $msg;
    X::AdHoc.from-slurpy(10, False, $msg).throw;
}

sub parse-string(Str:D $str-lit is copy,
                 UInt :$count is copy = 0,
                 Str:D :$opening-quote = '"',
                 Str:D :$closing-quote = '"',
                 Bool :$interpretable = True,
                 ErrorAction:D :$action = ignoreError --> Str:D) {
    return $common-obj.parse-string($str-lit, :$count, :$opening-quote, :$closing-quote, :$interpretable, :$action = ignoreError);
}

sub resolve-symbol(Variable:D $name --> Obj) {
    return $common-obj.resolve-symbol($name);
}



#`«««############################################################
#                                                               #
#                                                               #
#                                                               #
#                      The actual grammars                      #
#                                                               #
#                                                               #
#                                                               #
##############################################################»»»

grammar ExprBase is export {
    token obj                { [ <leadin> <identifier> || <value> ] }
    token leadin             { [ <sigil> <twigil>? ] }
    token sigil              { [ '$' || '@' || '%' || '&' ] }
    token twigil             { [ '*' || '?' ] }
    token identifier         { [ \w+ [ [ '-' || '::' ] \w+]* ] }
    token value              { [ <string-lit> || <int-lit> || <rat-lit> || <num-lit> || <complex-lit> || <path-lit> || <allomorph-lit> ] }
    token allomorph-lit      { [ '<' <int-lit> '>' || '<' <rat-lit> '>' || '<' <num-lit> '>' || '<' <complex-lit> '>' ] }
    token string-lit         { [ <dbl-str-lit> || <sngl-str-lit> || <str-q-lit> || <str-qq-lit> || <str-null> ] }
    token dbl-str-lit        { [ '"' <dbl-str-inside>?  '"' ] }
    token sngl-str-lit       { [ "'" <sngl-str-inside>? "'" ] }
    token dbl-str-inside     { [ <-["]>+ [ [ '\\\\' ]* [ '\\"' ]+ <-["]>+ ]* ] }
    token sngl-str-inside    { [ <-[']>+ [ [ '\\\\' ]* [ "\\'" ]+ <-[\']>+ ]* ] }
    token str-q-lit          { [ 'q'  ( <-[ 0..9 a..z A..Z \+ \- _ \* \$ \& ]> ) <{mkbody-regex(close-quote($0))}> <{mk-regex(close-quote($0))}> ] }
    token str-qq-lit         { [ 'qq' ( <-[ 0..9 a..z A..Z \+ \- _ \* \$ \& ]> ) <{mkbody-regex(close-quote($0))}> <{mk-regex(close-quote($0))}> ] }
    token str-null           { [ 'Str' ] }
    token int-lit            { [ <sign>? <natural-lit> ] }
    token sign               { [ '-' || '+' ] }
    token natural-lit        { [ <dec-lit> || <oct-lit> || <hex-lit> || <bin-lit> || <adverbial-lit> || <int-null> ] }
    token dec-lit            { [ \d+ [ '_' \d+ ]* ] }
    token oct-lit            { [ [ '0o' ] <[0..7]>+ [ '_' <[0..7]>+ ]* ] }
    token hex-lit            { [ [ '0x' || '0X' ] <xdigit>+ [ '_' <xdigit>+ ]* ] }
    token bin-lit            { [ [ '0b' ] <[0..1]>+ [ '_' <[0..1]>+ ]* ] }
    token adverbial-lit      { [ ':' ( \d+ ) '<' <{digits($0)}> '>' ] }
    token int-null           { [ 'Int' ] }
    token num-lit            { [ [ <mantissa> <num-e> <exponent> ] || <num-null> ] }
    token num-e              { [ 'e' || 'E' ] }
    token mantissa           { [ [ '-' || '+' ]? \d+ [ '.' \d+ ]?  ] }
    token exponent           { [ [ '-' || '+' ]? \d+ ] }
    token num-null           { [ 'Num' ] }
    token rat-lit            { [ <Rat-lit> || <Rat-Lit> || <rat-null> ] }
    token Rat-lit            { [ [ '-' || '+' ]? [ \d+ '.' \d+ || \d+ '/' \d+ ] ] }
    token Rat-Lit            { [ <numerator> '/' <denominator> ] }
    token numerator          { [ <int-lit> ] }
    token denominator        { [ ( <int-lit> ) <?{$0 != 0}> ] }
    token rat-null           { [ 'Rat' ] }
    token path-lit           { [ <path-lit-d> || <path-lit-new> || <path-null> ] }
    token path-lit-d         { [ <string-lit> '.IO' ] }
    token path-lit-new       { [ 'IO::Path.new(' \s* <string-lit> \s* ')' ] }
    token path-null          { [ 'IO::Path' ] }
    token complex-lit        { [ <complx-lit> || <comp-lit> || <cmplex-null> ] }
    token complx-lit         { [ <real-lit>  <imag-lit> 'i' ] }
    token comp-lit           { [ 'Complex.new(' \s* <real> \s* ',' \s* <imag> \s* ')' ] }
    token real               { [ <int-lit> || <rat-lit> || <num-lit> ] }
    token imag               { [ <int-lit> || <rat-lit> || <num-lit> ] }
    token real-lit           { [ [ '+' || '-' ]? \d+ [ '_' \d+ ]* [ '.' \d+ [ '_' \d+ ]* ]? [ [ 'e' || 'E' ] [ '+' || '-' ]? \d+ [ '_' \d+ ]* ]? ] }
    token imag-lit           { [ [ '-' || '+' ]  \d+ [ '_' \d+ ]* [ '.' \d+ [ '_' \d+ ]* ]? [ [ 'e' || 'E' ] [ '-' || '+' ]? \d+ [ '_' \d+ ]* ]? ] }
    token cmplex-null        { [ 'Complex' ] }
} # grammar ExprBase is export #

role ExprBaseActions is export {
    method mantissa($/) {
        my $mantissa = ~$/;
        my %arg1 = name => '$mantissa', value => $mantissa, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $mantissa;
    }
    method num-e($/) {
        my $num-e = ~$/;
        my %arg1 = name => '$num-e', value => $num-e, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $num-e;
    }
    method exponent($/) {
        my $exponent = ~$/;
        my %arg1 = name => '$exponent', value => $exponent, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $exponent;
    }
    method num-null($/) {
        my $num-null = ~$/;
        if $num-null eq 'Num' {
            $num-null = Num;
        } else {
            die-handle("$?FILE\[$?LINE\] weird how did we get here $num-null is a strange value for a Num.");
        }
        my %arg1 = name => '$num-null', value => $num-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $num-null;
    }
    method num-lit($/) {
        my $num-lit;
        if $/<mantissa> && $/<num-e> && $/<exponent> {
            $num-lit = ($/<mantissa>.made ~ $/<num-e>.made ~ $/<exponent>.made).Num;
        } elsif $/<num-null> {
            $num-lit = $/<num-null>.made;
        }
        my %arg1 = name => '$num-lit', value => $num-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $num-lit;
    }
    method dec-lit($/) {
        my $dec-lit = (~$/).Int;
        my %arg1 = name => '$dec-lit', value => $dec-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $dec-lit;
    }
    method oct-lit($/) {
        my $oct-lit = (~$/).Int;
        my %arg1 = name => '$oct-lit', value => $oct-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $oct-lit;
    }
    method hex-lit($/) {
        my $hex-lit = (~$/).Int;
        my %arg1 = name => '$hex-lit', value => $hex-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $hex-lit;
    }
    method bin-lit($/) {
        my $bin-lit = (~$/).Int;
        my %arg1 = name => '$bin-lit', value => $bin-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $bin-lit;
    }
    method adverbial-lit($/) {
        my $adverbial-lit = (~$/).Int;
        my %arg1 = name => '$adverbial-lit', value => $adverbial-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $adverbial-lit;
    }
    method int-null($/) {
        my $int-null;
        if $int-null eq 'Int' {
            $int-null = Int;
        } else {
            die-handle("$?FILE\[$?LINE\] weird how did we get here $int-null is a strange value for a Int.");
        }
        my %arg1 = name => '$int-null', value => $int-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $int-null;
    }
    method natural-lit($/) {
        my $natural-lit;
        if $/<dec-lit> {
            $natural-lit = $/<dec-lit>.made;
        } elsif $/<oct-lit> {
            $natural-lit = $/<oct-lit>.made;
        } elsif $/<hex-lit> {
            $natural-lit = $/<hex-lit>.made;
        } elsif $/<bin-lit> {
            $natural-lit = $/<bin-lit>.made;
        } elsif $/<adverbial-lit> {
            $natural-lit = $/<adverbial-lit>.made;
        } elsif $/<int-null> {
            $natural-lit = $/<int-null>.made;
        }
        my %arg1 = name => '$natural-lit', value => $natural-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $natural-lit;
    } # method natural-lit($/) #
    method sign($/) {
        my $sign = ~$/;
        if $sign eq '-' {
            $sign = -1;
        } else {
            $sign = 1;
        }
        my %arg1 = name => '$sign', value => $sign, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $sign;
    }
    method int-lit($/) {
        my $int-lit = $/<natural-lit>.made;
        if $/<sign> {
            my Int:D $sign = $/<sign>.made;
            $int-lit *= $sign with $int-lit;
        }
        my %arg1 = name => '$int-lit', value => $int-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $int-lit;
    }
    method real($/) {
        my $real;
        if $/<int-lit> {
            $real = $/<int-lit>.made;
        } elsif $/<rat-lit> {
            $real = $/< rat-lit>.made;
        } elsif $/<num-lit> {
            $real = $/<num-lit>.made;
        }
        my %arg1 = name => '$real', value => $real, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $real;
    }
    method imag($/) {
        my $imag;
        if $/<int-lit> {
            $imag = $/<int-lit>.made;
        } elsif $/<rat-lit> {
            $imag = $/< rat-lit>.made;
        } elsif $/<num-lit> {
            $imag = $/<num-lit>.made;
        }
        my %arg1 = name => '$imag', value => $imag, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $imag;
    }
    method comp-lit($/) {
        my $comp-lit = Complex.new($/<real>.made, $/<imag>.made);
        my %arg1 = name => '$comp-lit', value => $comp-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $comp-lit;
    }
    method real-lit($/) {
        my $real-lit = (~$/).Num;
        my %arg1 = name => '$real-lit', value => $real-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $real-lit;
    }
    method imag-lit($/) {
        my $imag-lit = ~$/;
        $imag-lit ~~ s/ 'i' $ //;
        $imag-lit = $imag-lit.Num if $imag-lit ne 'Num';
        my %arg1 = name => '$imag-lit', value => $imag-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $imag-lit;
    }
    method complx-lit($/) {
        my $complx-lit;
        my $real = $/<real-lit>.made;
        my $imag = $/<imag-lit>.made;
        with $real {
            with $imag {
                $complx-lit = Complex.new($real, $imag);
            } else {
                $complx-lit = Complex.new($real, 0);
            }
        } else {
            with $imag {
                $complx-lit = Complex.new(0, $imag);
            } else {
                $complx-lit = Complex;
            }
        }
        my %arg1 = name => '$real', value => $real, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$imag', value => $imag, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => '$complx-lit', value => $complx-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args =  %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        make $complx-lit;
    } # method complx-lit($/) #
    method cmplex-null($/) {
        my $cmplex-null = ~$/;
        if $cmplex-null eq 'Complex' {
            $cmplex-null = Complex;
        } else {
            die-handle("$?FILE\[$?LINE\] weird how did we get here $cmplex-null is a strange value for a complex numbber.");
        }
        my %arg1 = name => '$cmplex-null', value => $cmplex-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $cmplex-null;
    }
    method complex-lit($/) {
        my $complex-lit;
        if $/<comp-lit> {
            $complex-lit = $/<comp-lit>.made;
        } elsif $/<complx-lit> {
            $complex-lit = $/<complx-lit>.made;
        } elsif $/<cmplex-null> {
            $complex-lit = $/<cmplex-null>.made;
        }
        my %arg1 = name => '$complex-lit', value => $complex-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $complex-lit;
    }
    method Rat-lit($/) {
        my $Rat-lit = (~$/).Rat;
        my %arg1 = name => '$Rat-lit', value => $Rat-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $Rat-lit;
    }
    method numerator($/) {
        my $numerator = $/<int-lit>.made;
        my %arg1 = name => '$numerator', value => $numerator, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $numerator;
    }
    method denominator($/) {
        my $denominator = $/<int-lit>.made;
        my %arg1 = name => '$denominator', value => $denominator, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        die-handle(qq<Error: denominator == 0 division by zero not defined.>) if $denominator == 0;
        make $denominator;
    }
    method Rat-Lit($/) {
        my $Rat-Lit = Rat.new($/<numerator>.made, $/<denominator>.made);
        my %arg1 = name => '$Rat-Lit', value => $Rat-Lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $Rat-Lit;
    }
    method rat-null($/) {
        my $rat-null = ~$/;
        if $rat-null eq 'Rat' {
            $rat-null = Rat;
        } else {
            die-handle("$?FILE\[$?LINE\] weird how did we get here $rat-null is a strange value for a Rat.");
        }
        my %arg1 = name => '$rat-null', value => $rat-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $rat-null;
    }
    method rat-lit($/) {
        my $rat-lit;
        if $/<Rat-lit> {
            $rat-lit = $/<Rat-lit>.made;
        } elsif $/<Rat-Lit> {
            $rat-lit = $/<Rat-Lit>.made;
        } elsif $/<rat-null> {
            $rat-lit = $/<rat-null>.made;
        }
        my %arg1 = name => '$rat-lit', value => $rat-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $rat-lit;
    }
    method allomorph-lit($/) {
        my $allomorph-lit;
        my Bool:D        $raku-class = True;
        my Bool:D        $null       = False;
        my Definedness:D $def        = 'D';
        my VarType:D     $var        = literal;
        my Perms:D       $perms      = pmRead;
        my Variable:D    $name       = '';
        if $/<int-lit> {
            my $int     = $/<int-lit>.made;
            my $int-lit = $int.value;
            with $int-lit {
                $allomorph-lit = Obj[IntStr].new(<$int-lit>,         :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp  $null) = True;
                (temp  $def ) = 'U';
                $allomorph-lit = Obj[IntStr].new(IntStr,             :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<rat-lit> {
            my $rat-lit = $/<rat-lit>.made;
            with $rat-lit {
                $allomorph-lit = Obj[RatStr].new(<$rat-lit>,         :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp  $null) = True;
                (temp  $def ) = 'U';
                $allomorph-lit = Obj[RatStr].new(RatStr,             :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<num-lit> {
            my $num-lit = $/<num-lit>.made;
            with $num-lit {
                $allomorph-lit = Obj[NumStr].new(<$num-lit>,         :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp  $null) = True;
                (temp  $def ) = 'U';
                $allomorph-lit = Obj[NumStr].new(NumStr,             :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<complex-lit> {
            my $complex-lit = $/<complex-lit>.made;
            with $complex-lit {
                $allomorph-lit = Obj[ComplexStr].new(<$complex-lit>, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp  $null) = True;
                (temp  $def ) = 'U';
                $allomorph-lit = Obj[ComplexStr].new(ComplexStr,     :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        }
        my %arg1 = name => '$allomorph-lit', value => $allomorph-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $allomorph-lit;
    } # method allomorph-lit($/) #
    method dbl-str-inside($/) {
        my $dbl-str-inside = ~$/;
        my %arg1 = name => '$dbl-str-inside', value => $dbl-str-inside, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $dbl-str-inside;
    }
    method sngl-str-inside($/) {
        my $sngl-str-inside = ~$/;
        my %arg1 = name => '$sngl-str-inside', value => $sngl-str-inside, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $sngl-str-inside;
    }
    method dbl-str-lit($/) {
        my $dbl-str-lit = $/<dbl-str-inside>.made.Str;
        my Str:D $closing-quote = '"';
        my Str:D $opening-quote = '"';
        $dbl-str-lit = parse-string($dbl-str-lit, :$opening-quote, :$closing-quote, :interpretable);
        my %arg1 = name => '$opening-quote', value => $opening-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$closing-quote', value => $closing-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => '$dbl-str-lit', value => $dbl-str-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args =  %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        make $dbl-str-lit;
    }
    method sngl-str-lit($/) {
        my $sngl-str-lit = $/<sngl-str-inside>.made.Str;
        my Str:D $closing-quote = "'";
        my Str:D $opening-quote = "'";
        $sngl-str-lit = parse-string($sngl-str-lit, :$opening-quote, :$closing-quote, :!interpretable);
        my %arg1 = name => '$opening-quote', value => $opening-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$closing-quote', value => $closing-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => '$sngl-str-lit', value => $sngl-str-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args =  %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        make $sngl-str-lit;
    }
    method str-q-lit($/) {
        my $str-q-lit = (~$/).Str;
        die-handle("$?FILE\[$?LINE\] Error: q string form must start with 'q' {$str-q-lit.substr(0, 1)} found???") if $str-q-lit.substr(0, 1) eq 'q';
        $str-q-lit = $str-q-lit.substr(1); # trim off the 'q' #
        my Str:D $opening-quote = $str-q-lit.substr(0, 1);
        my Str:D $closing-quote = close-quote($opening-quote);
        die-handle("$?FILE\[$?LINE\] Error: wrong closing char expected $closing-quote but got {$str-q-lit.substr(*-1)}???") if $str-q-lit.substr(*-1) ne $closing-quote;
        $str-q-lit = $str-q-lit.substr(1, *-1); # trim off the 'opening and closing quote chars' #
        $str-q-lit = parse-string($str-q-lit, :$opening-quote, :$closing-quote, :!interpretable);
        my %arg1 = name => '$opening-quote', value => $opening-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$closing-quote', value => $closing-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => '$str-q-lit', value => $str-q-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args =  %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        make $str-q-lit;
    }
    method str-qq-lit($/) {
        my $str-qq-lit = (~$/).Str;
        die-handle("$?FILE\[$?LINE\] Error: qq string form must start with 'qq' {$str-qq-lit.substr(0, 2)} found") if $str-qq-lit.substr(0, 2) eq 'qq';
        $str-qq-lit = $str-qq-lit.substr(2); # trim off the 'qq' #
        my Str:D $opening-quote = $str-qq-lit.substr(0, 1);
        my Str:D $closing-quote = close-quote($opening-quote);
        die-handle("$?FILE\[$?LINE\] Error: wrong closing char expected $closing-quote but got {$str-qq-lit.substr(*-1)}???") if $str-qq-lit.substr(*-1) ne $closing-quote;
        $str-qq-lit = $str-qq-lit.substr(1, *-1); # trim off the 'opening and closing quote chars' #
        $str-qq-lit = parse-string($str-qq-lit, :$opening-quote, :$closing-quote, :interpretable);
        my %arg1 = name => '$opening-quote', value => $opening-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$closing-quote', value => $closing-quote, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => '$str-qq-lit', value => $str-qq-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args =  %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        make $str-qq-lit;
    }
    method str-null($/) {
        my $str-null = ~$/;
        if $str-null ne 'Str' {
            die-handle("$?FILE\[$?LINE\] Error: this is imposible howed we get here, what is this {$str-null}???");
        } else {
            $str-null = Str;
        }
        my %arg1 = name => '$str-null', value => $str-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $str-null;
    }
    method string-lit($/) {
        my $string-lit;
        if $/<dbl-str-lit> {
            $string-lit = $/<dbl-str-lit>.made;
        } elsif $/<sngl-str-lit> {
            $string-lit = $/<sngl-str-lit>.made;
        } elsif $/<str-q-lit> {
            $string-lit = $/<str-q-lit>.made;
        } elsif $/<str-qq-lit> {
            $string-lit = $/<str-qq-lit>.made;
        } elsif $/<str-null> {
            $string-lit = $/<str-null>.made;
        }
        my %arg1 = name => '$string-lit', value => $string-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $string-lit;
    }
    method path-lit-d($/) {
        my $path-lit-d = ~$/<string-lit>.made.IO;
        my %arg1 = name => '$path-lit-d', value => $path-lit-d, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $path-lit-d;
    }
    method path-lit-new($/) {
        my $path-lit-new = IO::Path.new(~$/<string-lit>.made);
        my %arg1 = name => '$path-lit-new', value => $path-lit-new, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $path-lit-new;
    }
    method path-null($/) {
        my $path-null = ~$/;
        if $path-null ne 'IO::Path' {
            die-handle("$?FILE\[$?LINE\] Error: this is imposible howed we get here, what is this {$path-null}???");
        } else {
            $path-null = IO::Path;
        }
        my %arg1 = name => '$path-null', value => $path-null, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $path-null;
    }
    method path-lit($/) {
        my $path-lit;
        if $/<path-lit-d> {
            my $path-lit = $/<path-lit-d>.made;
        } elsif $/<path-lit-new> {
            my $path-lit = $/<path-lit-new>.made;
        } elsif $/<path-null> {
            my $path-lit = $/<path-null>.made;
        }
        my %arg1 = name => '$path-lit', value => $path-lit, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $path-lit;
    }
    method value($/) {
        my $value;
        my Bool:D        $raku-class = True;
        my Bool:D        $null       = False;
        my VarType:D     $var        = literal;
        my Definedness:D $def        = 'D';
        my Perms:D       $perms      = pmRead;
        my Variable      $name       = '$value';
        if $/<string-lit> {
            my $string-lit = $/<string-lit>.made;
            with $string-lit {
                $value = Obj[Str].new($string-lit, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value = Obj[Str].new(Str, :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<int-lit> {
            my $int-lit = $/<int-lit>.made;
            with $int-lit {
                $value  = Obj[Int].new($int-lit, :$raku-class, :$null, :$def, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value  = Obj[Int].new($int-lit, :$raku-class, :$null, :$def, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<rat-lit> {
            my $rat-lit = $/<rat-lit>.made;
            with $rat-lit {
                $value = Obj[Rat].new($rat-lit, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value = Obj[Rat].new(Rat, :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<num-lit> {
            my $num-lit = $/<num-lit>.made;
            with $num-lit {
                $value = Obj[Num].new($num-lit, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value = Obj[Num].new(Rat, :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<complex-lit> {
            my $complex-lit = $/<complex-lit>.made;
            with $complex-lit {
                $value = Obj[Complex].new($complex-lit, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value = Obj[Complex].new(Complex, :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<path-lit> {
            my $path-lit = $/<path-lit>.made;
            with $path-lit {
                $value = Obj[IO::Path].new($path-lit, :$raku-class, :$null, :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            } else {
                (temp $null) = True;
                (temp $def)  = 'U';
                $value = Obj[IO::Path].new(Int, :$raku-class, :$null,  :$def, :$var, :$perms, :$name, :$common-obj, :$handle, :$debug);
            }
        } elsif $/<allomorph-lit> {
            $value = $/<allomorph-lit>.made;
        }
        my %arg1 = name => '$value', value => $value, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $value;
    } # method value($/) #
    method identifier($/) {
        my $identifier = ~$/;
        my %arg1 = name => '$identifier', value => $identifier, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $identifier;
    }
    method sigil($/) {
        my $sigil = ~$/;
        my %arg1 = name => '$sigil', value => $sigil, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $sigil;
    }
    method twigil($/) {
        my $twigil = ~$/;
        my %arg1 = name => '$twigil', value => $twigil, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $twigil;
    }
    method leadin($/) {
        my $leadin = $/<sigil>.made;
        if $/<twigil> {
            $leadin ~= $/<twigil>.made;
        }
        my %arg1 = name => '$leadin', value => $leadin, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $leadin;
    }
    method obj($/) {
        my $obj;
        if $/<leadin>  && $/<identifier> {
            my $var = $/<leadin>.made ~ $/<identifier>.made;
            my %arg_1 = name => '$var',  value => $var,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg_2 = name => 'self',  value => self,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @arg_s = %arg_1, %arg_2;
            dd-handle(|@arg_s) if $debug-grammar;
            $obj    = resolve-symbol($var);
            my %arg1 = name => '$var',  value => $var,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '$obj',  value => $obj,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg3 = name => 'self',  value => self,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2, %arg3;
            dd-handle(|@args) if $debug-grammar;
        } elsif $/<value> {
            $obj    = $/<value>.made;
            my %arg1 = name => '$obj',  value => $obj,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => 'self',  value => self,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2;
            dd-handle(|@args) if $debug-grammar;
        }
        #`««
        if $/<subscripts>  {
            my @subscripts = $/<subscript>».made;
            %obj = apply-subscripts(%obj, @subscripts);
        }
        #»»
        my %arg1 = name => '$obj', value => $obj, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $obj;
    }
} # role ExprBaseActions is export #

grammar Expr is ExprBase is export {
    token stuff          { [ <start-stuff>? <expr-or-var> <tail>? || <normal-text> ] }
    token start-stuff    { [ <inbetween> ]}
    token normal-text    { [ <inbetween> ] }
    token expr-or-var    { [ <dollar-var> || '{' \s* <expr> \s* '}' ] }
    token tail           { [ <stuff> ]}
    token dollar-var     { [ '$' <twigil>? <identifier> ] }
    token inbetween      { [ <-[ \{ \$ ]>+ ] }
    token expr           { [ \s* [ <add> || <subtract> || <mult-div> || <power> || <bracketed> || <val> ] \s* ] }
    token add            { [ <mult-div>+ % [ \s+ '+' \s+ ] ] } 
    token subtract       { [ <mult-div>+ % [ \s+ '-' \s+ ] ] } 
    token mult-div       { [ [ <mult> ] || [ <division> ] ] }
    token mult           { [ <power>+ % <mult-op> ] }
    token division       { [ <power>+ % <div-op>  ] }
    token lhs            { [ <negated> ] }
    token rhs            { [ <negated> ] }
    token negated        { [ <prefix-sign> <val> || <prefix-sign> <bracketed> || <prefix-sign> <expr> || <prefix-sign> <dollar-var> || <bracketed> || <val> ] }
    token bracketed      { [ '(' \s* <expr> \s* ')' ] }
    token mult-op        { [ \s+ [ '*' || '×' ] \s+ ] }
    token div-op         { [ \s+ [ '/' || '÷' ] \s+ ] }
    token power          { [ <lhs> <power-op> <rhs> || <negated> ] }
    token power-op       { [ \s+ [ '**' ] \s+ ] }
    token prefix-sign    { [ '-' || '+' ] }
    token val            { [ <dollar-var> || <obj> ] }
} # grammar Expr is ExprBase is export #

role  ExprActions does ExprBaseActions is export {
    
    # token val            { [ <dollar-var> || <obj> ] }
    method val($/) {
        my $val;
        if $/<dollar-var> {
            $val = $/<dollar-var>.made;
        } elsif $/<obj> {
            $val = $/<obj>.made;
        }
        #`«««
        if $/<modifiers> {
            my @modifiers = $/<modifiers>.made;
            %val = apply-modifiers(%val, @modifiers);
        }
        #»»»
        my %arg1 = name => '$val', value => $val, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $val;
    }
    # token mult-op        { [ '*' || '×' ] }
    method mult-op($/) {
        my $mult-op =~$/;
        my %arg1 = name => '$mult-op', value => $mult-op, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $mult-op;
    }
    # token div-op         { [ '/' || '÷' ] }
    method div-op($/) {
        my $div-op =~$/;
        my %arg1 = name => '$div-op', value => $div-op, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $div-op;
    }
    # token power-op       { [ '**' ] }
    method power-op($/) {
        my $power-op = ~$/;
        my %arg1 = name => '$power-op', value => $power-op, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $power-op;
    }
    # token prefix-sign    { [ '-' || '+' ] }
    method prefix-sign($/) {
        my $prefix-sign = ~$/;
        if $prefix-sign eq '-' {
            $prefix-sign = Obj[Int].new(-1, :$raku-class, :$null, :$def, :$var, :$perms, :name('&prefix-sign'), :$common-obj, :$handle, :$debug);
        } elsif $prefix-sign eq '+' {
            $prefix-sign = Obj[Int].new(+1, :$raku-class, :$null, :$def, :$var, :$perms, :name('&prefix-sign'), :$common-obj, :$handle, :$debug);
        }
        my %arg1 = name => '$prefix-sign', value => $prefix-sign, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $prefix-sign;
    }
    # token bracketed      { [ '(' <expr> ')' ] }
    method bracketed($/) {
        my $bracketed = $/<expr>.made;
        my %arg1 = name => '$bracketed', value => $bracketed, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $bracketed;
    }
    # token lhs            { [ <negated> ] }
    method lhs($/) {
        my $lhs = $/<negated>.made;
        my %arg1 = name => '$lhs', value => $lhs, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $lhs;
    }
    # token rhs            { [ <negated> ] }
    method rhs($/) {
        my $rhs = $/<negated>.made;
        my %arg1 = name => '$rhs', value => $rhs, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $rhs;
    }
    # token negated        { [ <prefix-sign> <val> || <prefix-sign> <bracketed> || <prefix-sign> <expr> || <prefix-sign> <dollar-var> || <bracketed> || <val> ] }
    method negated($/) {
        my $negated;
        if $/<prefix-sign> && $/<val> {
            $negated = mkObj($/<prefix-sign>.made.value * $/<val>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<prefix-sign> && $/<bracketed> {
            $negated = mkObj($/<prefix-sign>.made.value * $/<bracketed>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<prefix-sign> && $/<expr> {
            $negated = mkObj($/<prefix-sign>.made.value * $/<expr>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<prefix-sign> && $/<dollar-var> {
            $negated = mkObj($/<prefix-sign>.made.value * $/<dollar-var>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<bracketed> {
            $negated = mkObj($/<bracketed>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<val> {
            $negated = mkObj($/<val>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        }
        my %arg1 = name => 'self.Str', value => self.Str, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$negated', value => $negated, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        dd-handle(|@args) if $debug-grammar;
        make $negated;
    }
    # token power          { [ <lhs> <power-op> <rhs> || <negated> ] }
    method power($/) {
        my $power;
        if $/<lhs> && $/<power-op> && $/<rhs> {
            my $op  = $/<power-op>.made;
            $power  = mkObj($/<lhs>.made.value ** $/<rhs>.made.value, :$raku-class, :$null, :$def, :$var, :$perms, :name('&power'), :$common-obj, :$handle, :$debug);
        } elsif $/<negated> {
            $power = $/<negated>.made;
        }
        my %arg1 = name => '$power', value => $power, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $power;
    }
    # token mult           { [ <power>+ % <mult-op> ] }
    method mult($/) {
        my @mult = $/<power>».made;
        my $mult = mkObj(@mult.map( { .value } ).reduce(&infix:<*>), :$raku-class, :$null, :$def, :$var, :$perms, :name('&mult'), :$common-obj, :$handle, :$debug);
        my %arg1 = name => '@mult', value => @mult, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$mult', value => $mult, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        dd-handle(|@args) if $debug-grammar;
        make $mult;
    }
    # token division       { [ <power>+ % <div-op>  ] }
    method ($/) {
        my @division = $/<power>».made;
        my $division = mkObj(@division.map( { .value } ).reduce(&infix:<÷>), :$raku-class, :$null, :$def, :$var, :$perms, :name('&division'), :$common-obj, :$handle, :$debug);
        my %arg1 = name => '@division', value => @division, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$division', value => $division, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        dd-handle(|@args) if $debug-grammar;
        make $division;
    }
    # token mult-div       { [ [ <mult> ] || [ <division> ] ] }
    method mult-div($/) {
        my $mult-div;
        if $/<mult> {
            $mult-div = $/<mult>.made;
        } elsif $/<division> {
            $mult-div = $/<division>.made;
        }
        my %arg1 = name => '$mult-div', value => $mult-div, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $mult-div;
    }
    # token add            { [ <mult-div>+ % '+' ] } 
    method add($/) {
        my @add = $/<mult-div>».made;
        my $add = mkObj(@add.map( { .value } ).reduce(&infix:<+>), :$raku-class, :$null, :$def, :$var, :$perms, :name('&add'), :$common-obj, :$handle, :$debug);
        my %arg1 = name => '@add', value => @add, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$add', value => $add, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        dd-handle(|@args) if $debug-grammar;
        make $add;
    }
    # token subtract       { [ <mult-div>+ % '-' ] } 
    method subtract($/) {
        my @subtract = $/<mult-div>».made;
        my $subtract = mkObj(@subtract.map( { .value } ).reduce(&infix:<->), :$raku-class, :$null, :$def, :$var, :$perms,
                                                                            :name('&subtract'), :$common-obj, :$handle, :$debug);
        my %arg1 = name => '@subtract', value => @subtract, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => '$subtract', value => $subtract, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        dd-handle(|@args) if $debug-grammar;
        make $subtract;
    }
    # token inbetween      { [ <-[ \{ \$ ]>+ ] }
    method inbetween($/) {
        my $inbetween = ~$/;
        my %arg1 = name => '$inbetween', value => $inbetween, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $inbetween;
    }
    # token dollar-var     { [ '$' <twigil> <identifier> ] }
    method dollar-var($/) {
        my $dollar-var-name = '$';
        if $/<twigil> {
            $dollar-var-name ~= $/<twigil>.made;
        }
        $dollar-var-name ~= $/<identifier>.made;
        my $dollar-var    = resolve-symbol($dollar-var-name);
        my %arg1 = name => '$dollar-var-name', value => $dollar-var-name, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => $dollar-var-name,   value => $dollar-var,      place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg3 = name => 'self.Str',         value => self.Str,         place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2, %arg3;
        dd-handle(|@args) if $debug-grammar;
        if $dollar-var ~~ ObjBase {
            if $dollar-var.var == unknown-var {
                die-handle(qq<Error: \$dollar-var == $dollar-var-name == $dollar-var variable not found!!!>);
            }
        } else {
            die-handle(qq<Error: \$dollar-var == $dollar-var-name == $dollar-var>);
        }
        make $dollar-var;
    }
    # token expr           { [ \s* [ <add> || <subtract> || <mult-div> || <power> || <bracketed> || <val> ] \s* ] }
    method expr($/) {
        my $expr;
        if $/<add> {
            $expr = $/<add>.made;
        } elsif $/<subtract> {
            $expr = $/<subtract>.made;
        } elsif $/<mult-div> {
            $expr = $/<mult-div>.made;
        } elsif $/<power> {
            $expr = $/<power>.made;
        } elsif $/<bracketed> {
            $expr = $/<bracketed>.made;
        } elsif $/<val> {
            $expr = $/<val>.made;
        } 
        my %arg1 = name => '$expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $expr;
    }
    # token expr-or-var    { [ <dollar-var> || '{' \s* <expr> \s* '}' ] }
    method expr-or-var($/) {
        my $expr-or-var;
        if $/<dollar-var> {
            $expr-or-var = $/<dollar-var>.made;
        } elsif $/<expr> {
            $expr-or-var = $/<expr>.made;
        }
        my %arg1 = name => '$expr-or-var', value => $expr-or-var, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        if $expr-or-var ~~ ObjBase {
            if $expr-or-var.var ~~ unknown-var {
                die-handle(qq<Error: \$expr-or-var == $expr-or-var variable not found!!!>);
            }
        } else {
            die-handle(qq<Error: \$expr-or-var == $expr-or-var>);
        }
        dd-handle(|@args) if $debug-grammar;
        make $expr-or-var;
    }
    # token start-stuff    { [ <inbetween> ]}
    method start-stuff($/) {
        my $start-stuff = $/<inbetween>.made;
        my %arg1 = name => '$start-stuff', value => $start-stuff, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $start-stuff;
    }
    method normal-text($/) {
        my $normal-text = $/<inbetween>.made;
        my %arg1 = name => '$normal-text', value => $normal-text, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $normal-text;
    }
    # token tail           { [ <stuff> ]}
    method tail($/) {
        my $tail = $/<stuff>.made;
        my %arg1 = name => '$tail', value => $tail, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $tail;
    }
    # token stuff          { [ <start-stuff>? <expr-or-var> <tail>? || <normal-text> ] }
    method stuff($/) {
        my $stuff = '';
        if $/<expr-or-var> {
            if $/<start-stuff> {
                $stuff ~= $/<start-stuff>.made;
            }
            $stuff ~= $/<expr-or-var>.made.value.Str;
            if $/<tail> {
                $stuff ~= $/<tail>.made;
            }
        } elsif $/<normal-text> {
            $stuff ~= $/<normal-text>.made;
        }
        my %arg1 = name => '$stuff', value => $stuff, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        make $stuff;
    }
} # role  ExprActions does ExprBaseActions is export #

grammar Stuff is Expr is export {
    token TOP            { [ ^ \s* <stuff> \s* $ ] }
} # grammar Stuff is Expr is export #

class StuffActions does ExprActions does ExprBaseActions is export {
    method TOP($made) {
        my $TOP = $made<stuff>.made;
        my %arg1 = name => '$TOP', value => $TOP, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args;
        @args.push:  %arg1;
        dd-handle(|@args) if $debug-grammar;
        $made.make: $TOP;
    }
} # class StuffActions does ExprActions is export #

