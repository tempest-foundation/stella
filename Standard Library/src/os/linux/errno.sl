mod std.os.errno;
import "std/err.sl";

/// Maximum negative Linux syscall error magnitude (`-4095`).
const let MAX_ERRNO usize = 4095;

/// Linux `EINTR` raw errno value.
pub export const let EINTR u32 = 4;

/// Linux `EISDIR` raw errno value.
pub export const let EISDIR u32 = 21;

/// Lookup table mapping Linux `asm-generic` errno values `0..133` to `std.err.Code`.
const let LINUX_TO_CODE [134]std.err.Code = [
	.Success,
	.OperationNotPermitted,
	.NoSuchFileOrDirectory,
	.NoSuchProcess,
	.InterruptedSystemCall,
	.InputOutputError,
	.NoSuchDeviceOrAddress,
	.ArgumentListTooLong,
	.ExecFormatError,
	.BadFileDescriptor,
	.NoChildProcesses,
	.ResourceTemporarilyUnavailable,
	.CannotAllocateMemory,
	.PermissionDenied,
	.BadAddress,
	.BlockDeviceRequired,
	.DeviceOrResourceBusy,
	.FileExists,
	.InvalidCrossDeviceLink,
	.NoSuchDevice,
	.NotADirectory,
	.IsADirectory,
	.InvalidArgument,
	.TooManyOpenFilesInSystem,
	.TooManyOpenFiles,
	.InappropriateIoctlForDevice,
	.TextFileBusy,
	.FileTooLarge,
	.NoSpaceLeftOnDevice,
	.IllegalSeek,
	.ReadOnlyFileSystem,
	.TooManyLinks,
	.BrokenPipe,
	.NumericalArgumentOutOfDomain,
	.NumericalResultOutOfRange,
	.ResourceDeadlockAvoided,
	.FileNameTooLong,
	.NoLocksAvailable,
	.FunctionNotImplemented,
	.DirectoryNotEmpty,
	.TooManyLevelsOfSymbolicLinks,
	// 41 is unused on Linux (EWOULDBLOCK == EAGAIN == 11).
	.Unknown,
	.NoMessageOfDesiredType,
	.IdentifierRemoved,
	.ChannelNumberOutOfRange,
	.Level2NotSynchronized,
	.Level3Halted,
	.Level3Reset,
	.LinkNumberOutOfRange,
	.ProtocolDriverNotAttached,
	.NoCsiStructureAvailable,
	.Level2Halted,
	.InvalidExchange,
	.InvalidRequestDescriptor,
	.ExchangeFull,
	.NoAnode,
	.InvalidRequestCode,
	.InvalidSlot,
	// 58 is unused on Linux (EDEADLOCK == EDEADLK == 35).
	.Unknown,
	.BadFontFileFormat,
	.DeviceNotAStream,
	.NoDataAvailable,
	.TimerExpired,
	.OutOfStreamsResources,
	.MachineIsNotOnTheNetwork,
	.PackageNotInstalled,
	.ObjectIsRemote,
	.LinkHasBeenSevered,
	.AdvertiseError,
	.SrmountError,
	.CommunicationErrorOnSend,
	.ProtocolError,
	.MultihopAttempted,
	.RfsSpecificError,
	.BadMessage,
	.ValueTooLargeToBeStoredInDataType,
	.NameNotUniqueOnNetwork,
	.FileDescriptorInBadState,
	.RemoteAddressChanged,
	.CanNotAccessANeededSharedLibrary,
	.AccessingACorruptedSharedLibrary,
	.LibSectionInAOutCorrupted,
	.AttemptingToLinkInTooManySharedLibraries,
	.CannotExecASharedLibraryDirectly,
	.IllegalByteSequence,
	.InterruptedSystemCallShouldBeRestarted,
	.StreamsPipeError,
	.TooManyUsers,
	.SocketOperationOnNonSocket,
	.DestinationAddressRequired,
	.MessageTooLong,
	.ProtocolWrongTypeForSocket,
	.ProtocolNotAvailable,
	.ProtocolNotSupported,
	.SocketTypeNotSupported,
	.OperationNotSupported,
	.ProtocolFamilyNotSupported,
	.AddressFamilyNotSupportedByProtocol,
	.AddressAlreadyInUse,
	.CannotAssignRequestedAddress,
	.NetworkIsDown,
	.NetworkIsUnreachable,
	.NetworkDroppedConnectionOnReset,
	.SoftwareCausedConnectionAbort,
	.ConnectionResetByPeer,
	.NoBufferSpaceAvailable,
	.TransportEndpointIsAlreadyConnected,
	.TransportEndpointIsNotConnected,
	.CannotSendAfterTransportEndpointShutdown,
	.TooManyReferencesCannotSplice,
	.ConnectionTimedOut,
	.ConnectionRefused,
	.HostIsDown,
	.NoRouteToHost,
	.OperationAlreadyInProgress,
	.OperationNowInProgress,
	.StaleFileHandle,
	.StructureNeedsCleaning,
	.NotAXenixNamedTypeFile,
	.NoXenixSemaphoresAvailable,
	.IsANamedTypeFile,
	.RemoteIoError,
	.DiskQuotaExceeded,
	.NoMediumFound,
	.WrongMediumType,
	.OperationCanceled,
	.RequiredKeyNotAvailable,
	.KeyHasExpired,
	.KeyHasBeenRevoked,
	.KeyWasRejectedByService,
	.PreviousOwnerDied,
	.StateNotRecoverable,
	.OperationNotPossibleDueToRfKill,
	.MemoryPageHasHardwareError
];

/// Returns true if a raw Linux syscall return value lies in the kernel error range `[-4095, -1]`.
$[opt.inline, fn.pure]
pub export fn is_err(raw usize) bool {
	raw >= (0 -% MAX_ERRNO)
}

/// Extracts the positive Linux errno magnitude from an error syscall return value.
$[opt.inline, fn.pure]
pub export fn raw_errno(raw usize) u32 {
	if !is_err(raw) {
		return 0;
	}
	(0 -% raw) cast u32
}

/// Returns true if a raw Linux syscall return value represents `-EINTR`.
$[opt.inline, fn.pure]
pub export fn is_interrupted(raw usize) bool {
	raw_errno(raw) == EINTR
}

/// Converts a positive Linux errno number to a portable `std.err.Code`.
$[opt.inline, fn.pure]
pub export fn to_code(native u32) std.err.Code {
	if (native cast usize) >= LINUX_TO_CODE.len {
		return .Unknown;
	}
	LINUX_TO_CODE[native cast usize]
}

/// Decodes a raw Linux syscall return value into a portable `std.err.Code`.
$[opt.inline, fn.pure]
pub export fn decode(raw usize) std.err.Code {
	if !is_err(raw) {
		return .Success;
	}
	to_code(raw_errno(raw))
}

/// Converts a portable `std.err.Code` to its Linux `asm-generic` errno value, or `0` if unmapped.
$fn.pure
pub export fn from_code(code std.err.Code) u32 {
	if code == .Success || code == .Unknown {
		return 0;
	}
	for let mut i usize = 1; i < LINUX_TO_CODE.len; i += 1 {
		if LINUX_TO_CODE[i] == code {
			return i cast u32;
		}
	}
	0
}
