use v6.d;
unit module Gzz::Auto::Actual::Instance:ver<0.0.1>:auth<Francis Grizzly Smit (grizzly@smit.id.au)>;
use Grammar::Tracer;

use Gzz::Auto::Common;

#`«««#########################################
#                                            #
#     This module is ment to be a closure    #
#     should only be used from the main      #
#     module Distribution::Builder::Auto     #
#     the rest can recieve it from there     #
#     by call backs if needed.               #
#     init-instance-module-closure() is      #
#     the initialisation or constructor      #
#     for the instance.                      #
#                                            #
###########################################»»»

our $common-obj;

sub init-instance-module-closure(%meta, Str:D $log, Bool:D $debug, IO::Handle:D $handle, UInt:D $parse-max, GrammarBase $grammar-base = GrammarBase --> Bool:D) is export {
    $common-obj                = CommonObj.new(:%meta, :$log, :$handle, :$debug, :$parse-max, :$grammar-base);
    $grammar-base.common-obj   = $common-obj with $grammar-base;
    return True;
}
