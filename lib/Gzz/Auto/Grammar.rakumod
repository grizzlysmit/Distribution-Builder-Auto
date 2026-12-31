use v6.d;
use Gzz::Auto::Common;
use Gzz::Auto::Actual::Grammar;
use Grammar::Tracer;

unit class Gzz::Auto::Grammar:ver<0.0.1>:auth<Francis Grizzly Smit (grizzly@smit.id.au)> does GrammarBase;

    has              %.meta;
    has Bool:D       $.debug         = False;
    has IO::Handle:D $.handle        = '/dev/null'.IO.open: :append, :mode<rw>, :out-buffer(False);

    method new(CommonObj:D $common-obj, %meta, Bool:D $debug, IO::Handle:D $handle  --> Gzz::Auto::Grammar:D) {
        my $obj = self.bless(:$common-obj, :%meta, :$debug, :$handle);
        $obj.common-obj.grammar-base     = $obj;
        init-actual-grammar($obj.debug, $handle, $obj.common-obj, $obj);
        return $obj;
    }

    method get-debug(  --> Bool:D) {
        return $!debug;
    }
    method get-handle( --> IO::Handle:D) {
        return $!handle;
    }
    method dd-handle(Bool:D :$file-line = True, Bool:D :$double-space = True, *@var-names --> Bool:D) {
        return $!common-obj.dd-handle(:$file-line, :$double-space, |@var-names);
    }

    method die-handle(Str:D $msg --> Bool) {
        with %!meta«build»«log» {
            if %!meta«build»«log» ~~ rx/ ^ '/dev/null' $ / {
                $!handle = '/dev/tty'.IO.open: :append, :mode<rw>, :out-buffer(False);
            }
        }
        self.get-handle.say: $msg;
        X::AdHoc.from-slurpy(10, False, $msg).throw;
    }


    method eval-expr(Str:D $expr, IO::Handle:D :$handle = self.get-handle,
                                Bool :$debug = self.get-debug() --> Str:D) {
        return $expr if $expr eq '';
        my %arg1 = name => '$eval-expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg2 = name => 'self', value => self, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @args = %arg1, %arg2;
        self.dd-handle(|@args) if $!debug;
        my $actions = StuffActions;
        my $result  = Stuff.parse($expr, :enc('UTF-8'), :$actions).made;
        without $result {
            my Str:D $msg = qq<Error: nil result from grammar>;
            my %arg1 = name => '$eval-expr', value => $expr, place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my %arg2 = name => '$msg',       value => $msg,  place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
            my @args = %arg1, %arg2;
            self.dd-handle(|@args) if $!debug;
        }
        my %arg_1 = name => '$eval-expr', value => $expr,                                      place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg_2 = name => 'self',       value => self,                                       place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my %arg_3 = name => '$result',    value => $result // 'Error: bad value from grammar', place => "$?FILE\[$?LINE\] ({&?ROUTINE.name}): ";
        my @arg_s = %arg_1, %arg_2, %arg_3;
        self.dd-handle(|@arg_s) if $!debug;
        return $result // '';
    }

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
