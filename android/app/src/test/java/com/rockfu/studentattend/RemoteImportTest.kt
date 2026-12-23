package com.rockfu.studentattend

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class RemoteImportTest {
    @Test
    fun parsesDriveAndSheetLinks() {
        assertEquals(
            "1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM",
            DrivePhotoImport.fileId("https://drive.google.com/file/d/1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM/view"),
        )
        assertEquals(
            "1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM",
            DrivePhotoImport.fileId("請看 https://drive.google.com/open?id=1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM"),
        )
        assertEquals(
            "1DfWlpuqrReAY6wPf66knZaQd4mJIdk0i",
            DrivePhotoImport.folderId("https://drive.google.com/drive/folders/1DfWlpuqrReAY6wPf66knZaQd4mJIdk0i"),
        )
        assertNull(DrivePhotoImport.fileId("https://drive.google.com/drive/folders/1DfWlpuqrReAY6wPf66knZaQd4mJIdk0i"))
        assertEquals(
            "1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms",
            GoogleSheetImport.spreadsheetId("https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/edit#gid=0"),
        )
        assertEquals(
            "https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/export?format=csv&gid=0",
            GoogleSheetImport.exportUrl("https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/edit#gid=0"),
        )
        assertEquals(
            "1wKarkGVwMnNa85zUb78aqeqlr4gMQ6_ppIxM6CAox4M",
            GoogleSheetImport.spreadsheetId("https://docs.google.com/spreadsheets/d/1wKarkGVwMnNa85zUb78aqeqlr4gMQ6_ppIxM6CAox4M/edit?usp=sharing"),
        )
        assertEquals(
            "1DSwZTg-x4SGDiZJRBm7QAn1BBUqACwRc",
            DrivePhotoImport.fileId("https://drive.google.com/file/d/1DSwZTg-x4SGDiZJRBm7QAn1BBUqACwRc/view?usp=sharing"),
        )
    }
}
