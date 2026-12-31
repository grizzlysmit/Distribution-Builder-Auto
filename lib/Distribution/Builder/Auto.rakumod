use v6.d;
use File::Directory::Tree;
use Gzz::Auto::Common;
use Gzz::Auto::Grammar;
use Gzz::Auto::Actual::Instance;
use Grammar::Tracer;

unit class Distribution::Builder::Auto:ver<0.0.1>:auth<Francis Grizzly Smit (grizzly@smit.id.au)>;

=begin pod

=head1 Distribution::Builder::Auto

=begin head2

Table of Contents

=end head2

=item1 L<NAME|#name>
=item1 L<AUTHOR|#author>
=item1 L<VERSION|#version>
=item1 L<TITLE|#title>
=item1 L<SUBTITLE|#subtitle>
=item1 L<COPYRIGHT|#copyright>
=item1 L<Introduction|#introduction>

=NAME Distribution::Builder::Auto 
=AUTHOR Francis Grizzly Smit (grizzly@smit.id.au)
=VERSION 1.0.24
=TITLE Distribution::Builder::Auto
=SUBTITLE A set of B<Raku> module for running fairly arbitary scripts inside the META6.json files B«build» key.

=COPYRIGHT This library is free software; you can redistribute it and/or modify it under the Artistic License 2.0 L<LICENSE|https://github.com/grizzlysmit/Distribution-Builder-Auto/blob/main/LICENSE>


L<Top of Document|#table-of-contents>

=head2 Introduction

This is a set of B<Raku> Modules for running faily arbitary scripts durring the B<Raku> B<zef> install process, unfinished work in progress.



=end pod

has %.meta;





method build(IO() $work-dir = $*CWD --> Bool:D) {
    my Bool:D $debug = False;
    if %!meta<build>:exists && (%!meta<build><debug>:exists) {
        $debug = %!meta<build><debug> // True;
    }
    unless %!meta<build>:exists && (%!meta<build><log>:exists) {
        my IO::Handle:D $handle-tmp = "/dev/tty".IO.open: :append, :mode<rw>, :out-buffer(False);
        $handle-tmp.say: qq<Error: \%!meta<build><log> must exist and must be a string!!!!!!>;
    }
    my Str:D $log = resolve-dir(%!meta<build><log>);
    $log.IO.dirname.IO.mkdir if $debug && $log !~~ rx@ ^ '/dev/' .* $ @;
    my Bool:D $create = $log !~~ rx@ ^ '/dev/' .* $ @;
    my IO::Handle:D $handle = $log.IO.open: :append, :$create, :mode<rw>, :out-buffer(False);
    if $log ~~ rx@ ^ '/dev/tty' $ @ {
        $*OUT.open: :append, :mode<rw>, :out-buffer(False);
        $*ERR.open: :append, :mode<rw>, :out-buffer(False);
    } else {
        $*OUT = $handle;
        $*ERR = $handle;
    }
    
    my Proc $r;
    $handle.say: qq<\n\n$?FILE\[$?LINE\] ({&?ROUTINE.name}):\t>, '%!meta = ', %!meta.raku if $debug;
    $handle.say: qq<\n\n$?FILE\[$?LINE\] ({&?ROUTINE.name}):\t>, '$log = ', $log.raku if $debug;
    my %meta = %!meta<build>;
    
    my Int:D  $parse-max     = 32;
    $handle.say: '%meta = ', %meta.raku, qq<\n\n$?FILE\[$?LINE\] ({&?ROUTINE.name}):\n\n> if $debug;
    unless %meta<actions>:exists && (%meta<actions> ~~ Hash) {
        $handle.say: q«Error: %!meta<build><actions> must exist and must be a Hash!!!»;
    }
    $handle.say: '%meta = ', %meta.raku, qq<\n\n$?FILE\[$?LINE\] ({&?ROUTINE.name}):\n\n> if $debug;
    #`«««####################################################################
    #                                                                       #
    #                                                                       #
    #         Only call this here, any other classes or modules that        #
    #         call this will create conflicting closures.                   #
    #                                                                       #
    #                                                                       #
    ######################################################################»»»
    init-instance-module-closure(%meta, $log, $debug, $handle, $parse-max, GrammarBase);



    my $common-obj   := $Gzz::Auto::Actual::Instance::common-obj;                                                 



    #`«««###################################################################
    #                                                                      #
    #                                                                      #
    #        Finally we construct and initialize the Grammar object        #
    #        note: this hooks it's self up with the CommonObj class        #
    #                                                                      #
    #                                                                      #
    ######################################################################»»»

    my $grammar-base := Gzz::Auto::Grammar.new($common-obj, %meta, $debug, $handle);



    #`«««####################################################################
    #                                                                       #
    #                                                                       #
    #         Only call this here, any other classes or modules that        #
    #         call this will create conflicting closures.                   #
    #                                                                       #
    #                                                                       #
    ######################################################################»»»
    init-common-obj-closure($common-obj, $handle, $debug, $grammar-base);


    $common-obj.start();
    # TODO: finish this #
    #$handle.say: '%meta = ', %meta.raku if $debug;
    #`«««
    $common-obj.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): You need CMake to install this package!") unless shell 'which cmake';
    $common-obj.die-handle("$?FILE\[$?LINE\] ({&?ROUTINE.name}): You need Make to install this package!") unless shell 'which make';
    $$common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "actions" must be supplied inside field "build"]) without %meta«actions»;
    $$common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "%vars" must be supplied inside field "«build»«actions»"]) without %meta«actions»<%vars>;
    $$common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "&before" must be supplied inside field "«build»«actions»"]) without %meta«actions»<&before>;
    $$common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "@body-paths" must be supplied inside field "«build»«actions»"]) without %meta«actions»<@body-paths>;
    $$common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "&body" must be supplied inside field "«build»«actions»"]) without %meta«actions»<&body>;
    $common-obj.die-handle(qq[$?FILE\[$?LINE\] ({&?ROUTINE.name}): field "&after" must be supplied inside field "«build»«actions»"]) without %meta«actions»<&after>;
    #»»»

    True;
} # method build(IO() $work-dir = $*CWD)  #
