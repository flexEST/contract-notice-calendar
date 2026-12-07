use strict;
use warnings;
use JSON::PP ();
use Time::Local qw(timegm_modern);
my $json = JSON::PP->new->canonical->pretty;
my @weekdays = qw(sun mon tue wed thu fri sat);
sub date {
    my ($text) = @_;
    die "expected date in YYYY-MM-DD\n"
        unless defined $text && !ref($text) && $text =~ /\A([0-9]{4})-([0-9]{2})-([0-9]{2})\z/;
    my ($y,$m,$d)=(0+$1,0+$2,0+$3);
    die "year outside 1901-2099\n" if $y<1901 || $y>2099;
    my $epoch = eval { timegm_modern(0,0,0,$d,$m-1,$y) };
    die "invalid date $text\n" if !defined($epoch) || iso($epoch) ne $text;
    return $epoch;
}
sub iso {
    my @day=gmtime($_[0]); return sprintf '%04d-%02d-%02d',$day[5]+1900,$day[4]+1,$day[3];
}
sub load {
    my ($path)=@_; open my $input,'<:raw',$path or die "cannot open input: $!\n";
    local $/; return JSON::PP->new->utf8->decode(<$input>);
}
sub list {
    my ($data,$key)=@_; die "$key must be an array\n" unless ref($data->{$key}) eq 'ARRAY'; return @{$data->{$key}};
}
sub run {
    die "usage: perl notice.pl INPUT.json\n" unless @ARGV==1;
    my $data=load($ARGV[0]); die "expected JSON object\n" unless ref($data) eq 'HASH';
    die "unexpected top-level field\n" if grep {!/\A(?:weekend|holidays|notices)\z/} keys %$data;
    my (%closed,%holiday,%seen);
    my %valid=map {$_=>1} @weekdays;
    for my $name (list($data,'weekend')) {
        die "invalid or duplicate weekend weekday\n" unless defined $name && !ref($name) && $valid{$name} && !$closed{$name}++;
    }
    die "at least one weekday must be open\n" if keys(%closed)==7;
    for my $h (list($data,'holidays')) {
        my $d=date($h); die "duplicate holiday $h\n" if $holiday{$d}++;
    }
    my $business=sub { my $day=shift; return !$closed{$weekdays[(gmtime($day))[6]]} && !$holiday{$day}; };
    my @result;
    for my $r (list($data,'notices')) {
        die "expected notice object\n" unless ref($r) eq 'HASH';
        die "unexpected notice field\n" if grep {!/\A(?:id|event|offset|unit|roll)\z/} keys %$r;
        my ($id,$event,$offset,$unit,$roll)=@$r{qw(id event offset unit roll)};
        die "invalid or duplicate notice id\n" unless defined $id && !ref($id) && $id =~ /\A[A-Za-z0-9_.-]{1,80}\z/ && !$seen{$id}++;
        my $day=date($event);
        die "$id: offset must be an integer between -10000 and 10000\n"
            unless defined $offset && !ref($offset) && $offset =~ /\A-?[0-9]{1,5}\z/ && abs($offset)<=10000;
        die "$id: unit must be calendar or business\n" unless defined $unit && !ref($unit) && $unit =~ /\A(?:calendar|business)\z/;
        die "$id: roll must be none, previous, or next\n" unless defined $roll && !ref($roll) && $roll =~ /\A(?:none|previous|next)\z/;
        if ($unit eq 'calendar') { $day+=86400*$offset; }
        else {
            my $left=abs($offset); my $step=$offset<0 ? -86400 : 86400;
            while ($left) { $day+=$step; date(iso($day)); $left-- if $business->($day); }
        }
        my $raw=iso($day); date($raw);
        my $rolled=0;
        if ($roll ne 'none') {
            my $step=$roll eq 'previous' ? -86400 : 86400;
            until ($business->($day)) { $day+=$step; date(iso($day)); $rolled++; }
        }
        push @result,{ id=>$id,event=>$event,offset=>0+$offset,unit=>$unit,roll=>$roll,unadjusted_date=>$raw,notice_date=>iso($day),rolled_days=>$rolled };
    }
    @result=sort { $a->{notice_date} cmp $b->{notice_date} || $a->{id} cmp $b->{id} } @result;
    print $json->encode(\@result);
}
eval { run(); 1 } or do { my $why=$@ || "unknown error"; print STDERR $why; exit 2; };
