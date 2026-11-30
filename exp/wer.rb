# Ruby sets SEM_NOGPFAULTERRORBOX at startup, which keeps a crash away from
# Windows Error Reporting and so from its LocalDumps. Keep only
# SEM_FAILCRITICALERRORS.
require 'fiddle'

kernel32 = Fiddle.dlopen('kernel32')
Fiddle::Function.new(kernel32['SetErrorMode'], [Fiddle::TYPE_INT], Fiddle::TYPE_INT).call(0x0001)
