with Interfaces.C; use Interfaces.C;

with System; use System;
with System.Storage_Elements; use System.Storage_Elements;

with GNAT.OS_Lib; use GNAT.OS_Lib;

--  GNATCOLL.Mmap wants to be too smart for it's own good, and returns us a
--  pointer to a zero-length read-only string when mapping /dev/gpiomem, since
--  the reported file length is zero. So we use our own bindings instead.

private package RPIO.Mmap is
   type Mmap_Prot is new int;
   PROT_NONE  : constant Mmap_Prot := 16#00#;
   PROT_READ  : constant Mmap_Prot := 16#01#;
   PROT_WRITE : constant Mmap_Prot := 16#02#;
   PROT_EXEC  : constant Mmap_Prot := 16#04#;

   type Mmap_Flags is new int;
   MAP_SHARED  : constant Mmap_Flags := 16#01#;
   MAP_PRIVATE : constant Mmap_Flags := 16#02#;
   MAP_FIXED   : constant Mmap_Flags := 16#10#;

   MAP_FILE  : constant Mmap_Flags := 16#00#;
   MAP_ANON  : constant Mmap_Flags := 16#20#;
   MAP_32BIT : constant Mmap_Flags := 16#40#;

   MAP_FAILED : constant Address := System'To_Address (Integer_Address'Last);

   function Mmap
     (Addr   : Address;
      Size   : size_t;
      Prot   : Mmap_Prot;
      Flags  : Mmap_Flags;
      Fd     : File_Descriptor;
      Offset : Long_Integer) return Address
     with Import => True, Convention => C;

   procedure Munmap (Addr : Address; Length : size_t)
     with Import => True, Convention => C;

   Mmap_Failure : exception;

   procedure Assert_Success (Result : File_Descriptor);
   procedure Assert_Success (Result : Address);
end RPIO.Mmap;
