with GNAT.OS_Lib; use GNAT.OS_Lib;

package body RPIO.Mmap is
   procedure Raise_Errno is
   begin
      raise Mmap_Failure with Errno_Message (Errno, "Unknown error");
   end Raise_Errno;

   procedure Assert_Success (Result : Address) is
   begin
      if Result = MAP_FAILED then
         Raise_Errno;
      end if;
   end Assert_Success;

   procedure Assert_Success (Result : File_Descriptor) is
   begin
      if Result = Invalid_FD then
         Raise_Errno;
      end if;
   end Assert_Success;
end RPIO.Mmap;
