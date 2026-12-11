mod std.err;

/// Portable error codes returned by the standard library.
$!diag.discard("check or propagate error code")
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
	BufferTooSmall,
	EndOfFile,
	Overflow,
	InvalidUtf8,
	Unknown = 255
}

impl Code {
	/// Returns true if `self` is `.Success`.
	$[opt.inline, fn.pure]
	pub export fn is_ok(self Self) bool {
		self == .Success
	}

	/// Returns true if `self` is not `.Success`.
	$[opt.inline, fn.pure]
	pub export fn is_err(self Self) bool {
		self != .Success
	}

	/// Returns the symbolic variant name of `self`.
	$[opt.inline, fn.pure]
	pub export fn name(self Self) []u8 {
		@of.name.tag(self)
	}
}

/// Propagates a non-`.Success` `Code` to the enclosing function.
pub macro try_code(code std.err.Code) {
	let c std.err.Code = code;
	if c != .Success {
		return c;
	}
}
