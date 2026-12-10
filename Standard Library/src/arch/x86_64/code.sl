mod std.arch.err;
import "std/err.sl";

/// Linux errno values represented by the backend.
pub enum Code u8 {
	Success,
	OperationNotPermitted,
	NoSuchFileOrDirectory,
	NoSuchProcess,
	InterruptedSystemCall,
	InputOutputError,
	NoSuchDeviceOrAddress,
	ArgumentListTooLong,
	ExecFormatError,
	BadFileDescriptor,
	NoChildProcesses,
	ResourceTemporarilyUnavailable,
	CannotAllocateMemory,
	PermissionDenied,
	BadAddress,
	BlockDeviceRequired,
	DeviceOrResourceBusy,
	FileExists,
	InvalidCrossDeviceLink,
	NoSuchDevice,
	NotADirectory,
	IsADirectory,
	InvalidArgument,
	TooManyOpenFilesInSystem,
	TooManyOpenFiles,
	InappropriateIoctlForDevice,
	TextFileBusy,
	FileTooLarge,
	NoSpaceLeftOnDevice,
	IllegalSeek,
	ReadOnlyFileSystem,
	TooManyLinks,
	BrokenPipe,
	NumericalArgumentOutOfDomain,
	NumericalResultOutOfRange,
	ResourceDeadlockAvoided,
	FileNameTooLong,
	NoLocksAvailable,
	FunctionNotImplemented,
	DirectoryNotEmpty,
	TooManyLevelsOfSymbolicLinks,
	NoMessageOfDesiredType,
	IdentifierRemoved,
	ChannelNumberOutOfRange,
	Level2NotSynchronized,
	Level3Halted,
	Level3Reset,
	LinkNumberOutOfRange,
	ProtocolDriverNotAttached,
	NoCsiStructureAvailable,
	Level2Halted,
	InvalidExchange,
	InvalidRequestDescriptor,
	ExchangeFull,
	NoAnode,
	InvalidRequestCode,
	InvalidSlot,
	BadFontFileFormat,
	DeviceNotAStream,
	NoDataAvailable,
	TimerExpired,
	OutOfStreamsResources,
	MachineIsNotOnTheNetwork,
	PackageNotInstalled,
	ObjectIsRemote,
	LinkHasBeenSevered,
	AdvertiseError,
	SrmountError,
	CommunicationErrorOnSend,
	ProtocolError,
	MultihopAttempted,
	RfsSpecificError,
	BadMessage,
	ValueTooLargeToBeStoredInDataType,
	NameNotUniqueOnNetwork,
	FileDescriptorInBadState,
	RemoteAddressChanged,
	CanNotAccessANeededSharedLibrary,
	AccessingACorruptedSharedLibrary,
	LibSectionInAOutCorrupted,
	AttemptingToLinkInTooManySharedLibraries,
	CannotExecASharedLibraryDirectly,
	IllegalByteSequence,
	InterruptedSystemCallShouldBeRestarted,
	StreamsPipeError,
	TooManyUsers,
	SocketOperationOnNonSocket,
	DestinationAddressRequired,
	MessageTooLong,
	ProtocolWrongTypeForSocket,
	ProtocolNotAvailable,
	ProtocolNotSupported,
	SocketTypeNotSupported,
	OperationNotSupported,
	ProtocolFamilyNotSupported,
	AddressFamilyNotSupportedByProtocol,
	AddressAlreadyInUse,
	CannotAssignRequestedAddress,
	NetworkIsDown,
	NetworkIsUnreachable,
	NetworkDroppedConnectionOnReset,
	SoftwareCausedConnectionAbort,
	ConnectionResetByPeer,
	NoBufferSpaceAvailable,
	TransportEndpointIsAlreadyConnected,
	TransportEndpointIsNotConnected,
	CannotSendAfterTransportEndpointShutdown,
	TooManyReferencesCannotSplice,
	ConnectionTimedOut,
	ConnectionRefused,
	HostIsDown,
	NoRouteToHost,
	OperationAlreadyInProgress,
	OperationNowInProgress,
	StaleFileHandle,
	StructureNeedsCleaning,
	NotAXenixNamedTypeFile,
	NoXenixSemaphoresAvailable,
	IsANamedTypeFile,
	RemoteIoError,
	DiskQuotaExceeded,
	NoMediumFound,
	WrongMediumType,
	OperationCanceled,
	RequiredKeyNotAvailable,
	KeyHasExpired,
	KeyHasBeenRevoked,
	KeyWasRejectedByService,
	PreviousOwnerDied,
	StateNotRecoverable,
	OperationNotPossibleDueToRfKill,
	MemoryPageHasHardwareError,
	NotSupportedParameterOrOption,
	Unknown = 255
}

/// Converts a Linux errno value to a portable error code.
pub export fn to_portable(code Code) std.err.Code {
	if code == .Success {
		return .Success;
	}
	if code >= .OperationNotPermitted && code <= .TooManyLevelsOfSymbolicLinks {
		return code cast _;
	}
	if code >= .NoMessageOfDesiredType && code <= .NotSupportedParameterOrOption {
		return code cast _;
	}
	.Unknown
}

/// Converts a portable error code to a Linux errno value.
pub export fn to_backend(code std.err.Code) Code {
	if code == .Success {
		return .Success;
	}
	if code >= .OperationNotPermitted
		&& code <= .TooManyLevelsOfSymbolicLinks {
		return code cast _;
	}
	if code >= .NoMessageOfDesiredType
		&& code <= .NotSupportedParameterOrOption {
		return code cast _;
	}
	.Unknown
}
